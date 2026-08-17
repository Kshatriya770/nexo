import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../contracts.dart';
import '../dao/paired_device_dao.dart';
import '../database.dart';
import '../mapping.dart';
import '../storage_guard.dart';

/// The paired-device store, and therefore the source of TLS trust.
///
/// Everything here exists to serve one property: [watchActive] emits when, and
/// only when, the set of certificates the transport should trust has actually
/// changed.
final class DriftPairedDeviceRepository implements PairedDeviceRepository {
  DriftPairedDeviceRepository(
    NexoDatabase database, {
    Clock clock = const SystemClock(),
    NexoLogger logger = const NullLogger(),
  }) : _dao = PairedDeviceDao(database),
       _clock = clock,
       _logger = logger;

  final PairedDeviceDao _dao;
  final Clock _clock;
  final NexoLogger _logger;

  @override
  Future<Result<void>> upsert(PairedDevice device) {
    // No validation of certificatePem here beyond the schema's NOT NULL: the
    // certificate is parsed and fingerprinted by nexo_security during pairing,
    // and re-deriving the deviceId at the storage layer would be a second,
    // divergent implementation of identity (CLAUDE.md rule 7).
    return guardStorage(
      'pairedDevices.upsert',
      () => _dao.upsert(device.toCompanion()),
      logger: _logger,
      context: {'deviceId': device.deviceId},
    );
  }

  @override
  Future<Result<PairedDevice?>> findById(String deviceId) {
    return guardStorage(
      'pairedDevices.findById',
      () async => (await _dao.findById(deviceId))?.toDomain(),
      logger: _logger,
      context: {'deviceId': deviceId},
    );
  }

  @override
  Future<Result<List<PairedDevice>>> listActive() {
    return guardStorage(
      'pairedDevices.listActive',
      () async => (await _dao.listActive())
          .map((row) => row.toDomain())
          .toList(growable: false),
      logger: _logger,
    );
  }

  @override
  Future<Result<void>> revoke(String deviceId) async {
    final result = await guardStorage(
      'pairedDevices.revoke',
      () => _dao.revoke(deviceId, _clock.now()),
      logger: _logger,
      context: {'deviceId': deviceId},
    );

    return result.flatMap((outcome) {
      switch (outcome) {
        case RevokeOutcome.revoked:
        // Revoking twice is not an error. The user's intent is already
        // satisfied, and reporting a failure here would make a retried
        // revocation look like it had not worked.
        case RevokeOutcome.alreadyRevoked:
          return okVoid;
        case RevokeOutcome.notFound:
          return Err<void>(
            NexoFailure(
              code: FailureCode.peerNotPaired,
              message: 'Cannot revoke a device that is not paired',
              context: {'deviceId': deviceId},
            ),
          );
      }
    });
  }

  /// Emits the trusted set, and only when that set changes.
  ///
  /// Drift invalidates a watch query on *any* write to `paired_devices`, so a
  /// `lastSeenAt` heartbeat would otherwise emit here — and every emission
  /// costs the transport a `SecurityContext` rebuild and a listener restart
  /// (mTLS spike finding F3). The distinct filter compares the only projection
  /// that matters to trust: the ordered list of (deviceId, certificatePem).
  ///
  /// Revocation *does* change that projection, because the underlying query
  /// excludes revoked rows. That is what makes revocation enforced at the TLS
  /// layer rather than merely hidden in the UI.
  @override
  Stream<List<PairedDevice>> watchActive() {
    final rows = guardStream(
      _dao.watchActive(),
      'pairedDevices.watchActive',
      logger: _logger,
    );

    return rows
        .map(
          (rows) => rows.map((row) => row.toDomain()).toList(growable: false),
        )
        .distinct(_sameTrustAnchors);
  }

  static bool _sameTrustAnchors(
    List<PairedDevice> previous,
    List<PairedDevice> next,
  ) {
    if (previous.length != next.length) return false;
    for (var i = 0; i < previous.length; i++) {
      if (previous[i].deviceId != next[i].deviceId ||
          previous[i].certificatePem != next[i].certificatePem) {
        return false;
      }
    }
    return true;
  }
}
