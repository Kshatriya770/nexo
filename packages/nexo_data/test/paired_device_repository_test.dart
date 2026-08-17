import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late NexoDatabase db;
  late FakeClock clock;
  late DriftPairedDeviceRepository repo;

  setUp(() {
    db = newTestDatabase();
    clock = FakeClock(t0);
    repo = DriftPairedDeviceRepository(db, clock: clock);
  });

  group('persistence', () {
    test('round-trips a device including its certificate', () async {
      final mac = device(
        'mac-1',
        name: 'MacBook',
        platform: DevicePlatform.macos,
      );
      expectOk(await repo.upsert(mac));

      final found = expectOk(await repo.findById('mac-1'));
      expect(found, isNotNull);
      expect(found!.name, 'MacBook');
      expect(found.platform, DevicePlatform.macos);
      // The whole point of the table. A row without this cannot be
      // authenticated at all.
      expect(found.certificatePem, mac.certificatePem);
      expect(found.pairedAt, t0);
      expect(found.isRevoked, isFalse);
    });

    test('upsert replaces rather than duplicating', () async {
      expectOk(await repo.upsert(device('mac-1', name: 'Old name')));
      expectOk(await repo.upsert(device('mac-1', name: 'New name')));

      final active = expectOk(await repo.listActive());
      expect(active, hasLength(1));
      expect(active.single.name, 'New name');
    });

    test('findById returns null for an unknown device', () async {
      expect(expectOk(await repo.findById('nobody')), isNull);
    });

    test('listActive excludes revoked devices', () async {
      expectOk(await repo.upsert(device('mac-1')));
      expectOk(await repo.upsert(device('android-1')));
      expectOk(await repo.revoke('android-1'));

      final active = expectOk(await repo.listActive());
      expect(active.map((d) => d.deviceId), ['mac-1']);
    });

    test('a revoked device is kept as a tombstone, not deleted', () async {
      expectOk(await repo.upsert(device('mac-1')));
      clock.advance(const Duration(hours: 2));
      expectOk(await repo.revoke('mac-1'));

      final found = expectOk(await repo.findById('mac-1'));
      expect(found, isNotNull);
      expect(found!.isRevoked, isTrue);
      expect(found.revokedAt, t0.add(const Duration(hours: 2)));
      // Retained so history keeps the device's name and so a stale pairing
      // attempt cannot silently re-trust the same certificate.
      expect(found.certificatePem, isNotEmpty);
    });
  });

  group('revoke', () {
    test('fails with peerNotPaired for an unknown device', () async {
      final failure = expectErr(await repo.revoke('nobody'));
      expect(failure.code, FailureCode.peerNotPaired);
    });

    test('is idempotent', () async {
      expectOk(await repo.upsert(device('mac-1')));
      expectOk(await repo.revoke('mac-1'));

      // Revoking twice is the user's intent already satisfied, not an error.
      expectOk(await repo.revoke('mac-1'));
    });

    test('does not move revokedAt on a second call', () async {
      expectOk(await repo.upsert(device('mac-1')));
      expectOk(await repo.revoke('mac-1'));
      final firstRevocation = expectOk(await repo.findById('mac-1'))!.revokedAt;

      clock.advance(const Duration(days: 1));
      expectOk(await repo.revoke('mac-1'));

      expect(
        expectOk(await repo.findById('mac-1'))!.revokedAt,
        firstRevocation,
      );
    });
  });

  group('watchActive drives the TLS trust bundle', () {
    test('emits the current set immediately', () async {
      expectOk(await repo.upsert(device('mac-1')));

      final first = await repo.watchActive().first;
      expect(first.map((d) => d.deviceId), ['mac-1']);
    });

    test('emits on pair', () async {
      final emissions = <List<PairedDevice>>[];
      final sub = repo.watchActive().listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      expectOk(await repo.upsert(device('mac-1')));
      await pumpEventQueue();

      expect(emissions.last.map((d) => d.deviceId), ['mac-1']);
    });

    test('emits on revoke — this is what makes revocation enforced', () async {
      expectOk(await repo.upsert(device('mac-1')));
      expectOk(await repo.upsert(device('android-1')));

      final emissions = <List<PairedDevice>>[];
      final sub = repo.watchActive().listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      expect(emissions.last, hasLength(2));

      expectOk(await repo.revoke('android-1'));
      await pumpEventQueue();

      // Without this emission the transport keeps a SecurityContext whose
      // trust anchors still include the revoked peer, and revocation is
      // cosmetic (mTLS spike finding F3).
      expect(emissions.last.map((d) => d.deviceId), ['mac-1']);
      expect(
        emissions.last.map((d) => d.certificatePem),
        isNot(contains(contains('android-1'))),
      );
    });

    test('does NOT emit when only lastSeenAt changes', () async {
      final mac = device('mac-1');
      expectOk(await repo.upsert(mac));

      final emissions = <List<PairedDevice>>[];
      final sub = repo.watchActive().listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      final countAfterSubscribe = emissions.length;

      // A discovery heartbeat. Drift invalidates the watch query on any write
      // to the table, so without the trust-projection filter this would cost a
      // SecurityContext rebuild and a listener restart every few seconds.
      for (var i = 1; i <= 3; i++) {
        expectOk(
          await repo.upsert(
            mac.copyWith(lastSeenAt: t0.add(Duration(minutes: i))),
          ),
        );
        await pumpEventQueue();
      }

      expect(emissions.length, countAfterSubscribe);
    });

    test('DOES emit when a certificate is rotated for the same deviceId', () async {
      expectOk(await repo.upsert(device('mac-1', certificate: 'CERT-A')));

      final emissions = <List<PairedDevice>>[];
      final sub = repo.watchActive().listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();
      final before = emissions.length;

      expectOk(await repo.upsert(device('mac-1', certificate: 'CERT-B')));
      await pumpEventQueue();

      // The device count is unchanged, so a naive length comparison would miss
      // this — and the transport would keep trusting the old certificate.
      expect(emissions.length, greaterThan(before));
      expect(emissions.last.single.certificatePem, 'CERT-B-mac-1');
    });
  });
}
