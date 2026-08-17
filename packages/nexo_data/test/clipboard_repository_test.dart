import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late NexoDatabase db;
  late FakeClock clock;
  late ClipboardRetention retention;
  late DriftClipboardRepository repo;

  setUp(() {
    db = newTestDatabase();
    clock = FakeClock(t0);
    retention = ClipboardRetention.defaultRetention;
    repo = DriftClipboardRepository(
      db,
      clock: clock,
      retention: () => retention,
    );
  });

  test('the default retention is the shortest option', () {
    // PRD §31: "Default behavior should favor privacy." Clipboard content is
    // the most sensitive data Nexo holds, so keeping it must be opt-in.
    expect(ClipboardRetention.defaultRetention, ClipboardRetention.oneHour);
  });

  group('persistence', () {
    test('round-trips an item', () async {
      expectOk(
        await repo.add(
          clipboardItem(
            'C1',
            content: 'https://example.com',
            contentType: TransferType.url,
            isSensitive: true,
            sourceDeviceId: 'mac-1',
          ),
        ),
      );

      final recent = expectOk(await repo.recent());
      expect(recent, hasLength(1));
      final item = recent.single;
      expect(item.content, 'https://example.com');
      expect(item.contentType, TransferType.url);
      expect(item.isSensitive, isTrue);
      // The loop-breaker for PRD §29: without this, an item received from a
      // peer would be echoed straight back to it.
      expect(item.sourceDeviceId, 'mac-1');
    });

    test('never leaks content through toString', () {
      // PRD §43. A clipboard item reaches logs and crash reports through
      // exactly this path.
      final item = clipboardItem('C1', content: 'hunter2-super-secret');
      expect(item.toString(), isNot(contains('hunter2-super-secret')));
    });

    test('returns newest first', () async {
      for (var i = 0; i < 3; i++) {
        expectOk(
          await repo.add(
            clipboardItem('C$i', createdAt: t0.add(Duration(minutes: i))),
          ),
        );
      }
      expect(expectOk(await repo.recent()).map((c) => c.id), [
        'C2',
        'C1',
        'C0',
      ]);
    });
  });

  group('retention is stamped at write time', () {
    test('applies the configured retention when none is given', () async {
      retention = ClipboardRetention.oneDay;
      expectOk(await repo.add(clipboardItem('C1')));

      expect(
        expectOk(await repo.recent()).single.expiresAt,
        t0.add(const Duration(hours: 24)),
      );
    });

    test('stores no deadline when retention is forever', () async {
      retention = ClipboardRetention.forever;
      expectOk(await repo.add(clipboardItem('C1')));

      // Null rather than a far-future date, so "forever" cannot later be
      // reinterpreted by a retention change.
      expect(expectOk(await repo.recent()).single.expiresAt, isNull);
    });

    test(
      'changing retention does not resurrect an already-expired item',
      () async {
        retention = ClipboardRetention.oneHour;
        expectOk(await repo.add(clipboardItem('C1')));

        clock.advance(const Duration(hours: 2));
        // The user lengthens retention after the item's deadline has passed.
        // If expiry were recomputed at read time from the *current* setting,
        // this item would come back from the dead.
        retention = ClipboardRetention.sevenDays;

        expect(expectOk(await repo.recent()), isEmpty);
      },
    );

    test('an explicit deadline on the item overrides the setting', () async {
      retention = ClipboardRetention.sevenDays;
      final deadline = t0.add(const Duration(minutes: 5));
      expectOk(await repo.add(clipboardItem('C1', expiresAt: deadline)));

      expect(expectOk(await repo.recent()).single.expiresAt, deadline);
    });
  });

  group('deleteExpired', () {
    test('actually deletes expired rows', () async {
      retention = ClipboardRetention.oneHour;
      expectOk(await repo.add(clipboardItem('old', createdAt: t0)));
      expectOk(
        await repo.add(
          clipboardItem('new', createdAt: t0.add(const Duration(minutes: 59))),
        ),
      );

      clock.advance(const Duration(hours: 1));
      expectOk(await repo.deleteExpired(clock.now()));

      // Read through the raw table, not the repository: the repository also
      // filters on expiry, so it would report success even if nothing had been
      // deleted.
      final rows = await db.select(db.clipboardItems).get();
      expect(rows.map((r) => r.id), ['new']);
    });

    test('never deletes items with no deadline', () async {
      retention = ClipboardRetention.forever;
      expectOk(await repo.add(clipboardItem('kept')));

      clock.advance(const Duration(days: 3650));
      expectOk(await repo.deleteExpired(clock.now()));

      final rows = await db.select(db.clipboardItems).get();
      expect(rows.map((r) => r.id), ['kept']);
    });

    test('expiry is inclusive of the deadline', () async {
      retention = ClipboardRetention.oneHour;
      expectOk(await repo.add(clipboardItem('C1')));

      clock.advance(const Duration(hours: 1));
      expectOk(await repo.deleteExpired(clock.now()));

      expect(await db.select(db.clipboardItems).get(), isEmpty);
    });
  });

  group('reads', () {
    test('hide expired items even before the sweeper has run', () async {
      retention = ClipboardRetention.oneHour;
      expectOk(await repo.add(clipboardItem('C1')));

      clock.advance(const Duration(hours: 2));

      expect(expectOk(await repo.recent()), isEmpty);
      // Still on disk — deleteExpired is the mechanism, this is defence in
      // depth so an unswept item is never shown.
      expect(await db.select(db.clipboardItems).get(), hasLength(1));
    });

    test(
      'watchRecent re-filters against a fresh clock on every emission',
      () async {
        retention = ClipboardRetention.oneHour;
        expectOk(await repo.add(clipboardItem('C1')));

        final emissions = <List<ClipboardItem>>[];
        final sub = repo.watchRecent().listen(emissions.add);
        addTearDown(sub.cancel);
        await pumpEventQueue();
        expect(emissions.last, hasLength(1));

        // The SQL predicate was bound when the stream was subscribed. Only the
        // per-emission Dart filter can notice that time has moved on.
        clock.advance(const Duration(hours: 2));
        expectOk(await repo.add(clipboardItem('C2', createdAt: clock.now())));
        await pumpEventQueue();

        expect(emissions.last.map((c) => c.id), ['C2']);
      },
    );

    test('rejects a non-positive limit', () async {
      expect(
        expectErr(await repo.recent(limit: 0)).code,
        FailureCode.storageFailure,
      );
    });
  });
}
