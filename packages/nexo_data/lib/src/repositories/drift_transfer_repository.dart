import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../contracts.dart';
import '../dao/transfer_dao.dart';
import '../database.dart';
import '../mapping.dart';
import '../storage_guard.dart';

final class DriftTransferRepository implements TransferRepository {
  DriftTransferRepository(
    NexoDatabase database, {
    NexoLogger logger = const NullLogger(),
  }) : _dao = TransferDao(database),
       _logger = logger;

  final TransferDao _dao;
  final NexoLogger _logger;

  /// Persists whatever the domain state machine produced.
  ///
  /// This layer never decides a transfer's status. `applyTransition` in
  /// `nexo_domain` is the only thing permitted to do that, and duplicating any
  /// part of it here would let the persisted lifecycle diverge from the one
  /// the transport and UI agree on.
  @override
  Future<Result<void>> save(Transfer transfer) {
    return guardStorage(
      'transfers.save',
      () => _dao.save(transfer.toCompanion()),
      logger: _logger,
      context: {'transferId': transfer.id, 'status': transfer.status.name},
    );
  }

  @override
  Future<Result<Transfer?>> findById(String id) {
    return guardStorage(
      'transfers.findById',
      () async => (await _dao.findById(id))?.toDomain(),
      logger: _logger,
      context: {'transferId': id},
    );
  }

  @override
  Future<Result<List<Transfer>>> history({
    int limit = 50,
    int offset = 0,
    TransferType? type,
  }) {
    if (limit <= 0 || offset < 0) {
      return Future.value(
        Err(
          NexoFailure(
            code: FailureCode.storageFailure,
            message: 'history() requires limit > 0 and offset >= 0',
            context: {'limit': limit, 'offset': offset},
          ),
        ),
      );
    }

    return guardStorage(
      'transfers.history',
      () async => (await _dao.history(
        limit: limit,
        offset: offset,
        type: type,
      )).map((row) => row.toDomain()).toList(growable: false),
      logger: _logger,
      context: {'limit': limit, 'offset': offset, 'type': type?.name},
    );
  }

  @override
  Stream<List<Transfer>> watchActive() {
    return guardStream(
      _dao.watchActive(),
      'transfers.watchActive',
      logger: _logger,
    ).map((rows) => rows.map((row) => row.toDomain()).toList(growable: false));
  }

  /// Durable progress for resume.
  ///
  /// A report that is not newer than what is stored is a normal, expected
  /// event — a late chunk from an attempt that has already been superseded —
  /// so it succeeds without writing. A report for a transfer that does not
  /// exist is a real bug and fails loudly.
  @override
  Future<Result<void>> recordProgress(String id, int bytesTransferred) async {
    if (bytesTransferred < 0) {
      return Err(
        NexoFailure(
          code: FailureCode.transferOffsetConflict,
          message: 'Progress cannot be negative',
          context: {'transferId': id, 'bytesTransferred': bytesTransferred},
        ),
      );
    }

    final result = await guardStorage(
      'transfers.recordProgress',
      () => _dao.recordProgress(id, bytesTransferred),
      logger: _logger,
      context: {'transferId': id},
    );

    return result.flatMap((outcome) {
      switch (outcome) {
        case ProgressOutcome.recorded:
        case ProgressOutcome.ignoredNotNewer:
          return okVoid;
        case ProgressOutcome.notFound:
          return Err<void>(
            NexoFailure(
              code: FailureCode.storageFailure,
              message: 'No transfer with this id to record progress against',
              context: {'transferId': id},
            ),
          );
      }
    });
  }
}
