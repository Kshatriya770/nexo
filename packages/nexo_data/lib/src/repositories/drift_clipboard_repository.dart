import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../contracts.dart';
import '../dao/clipboard_dao.dart';
import '../database.dart';
import '../mapping.dart';
import '../storage_guard.dart';

/// Supplies the currently configured retention (PRD §31).
///
/// Injected rather than stored here: the setting belongs to the app's settings
/// layer, which the Lead owns. Nexo's data layer only needs to know what the
/// answer is at the moment an item is written.
typedef RetentionSource = ClipboardRetention Function();

ClipboardRetention _privacyFavouringDefault() =>
    ClipboardRetention.defaultRetention;

final class DriftClipboardRepository implements ClipboardRepository {
  DriftClipboardRepository(
    NexoDatabase database, {
    Clock clock = const SystemClock(),
    RetentionSource retention = _privacyFavouringDefault,
    NexoLogger logger = const NullLogger(),
  }) : _dao = ClipboardDao(database),
       _clock = clock,
       _retention = retention,
       _logger = logger;

  final ClipboardDao _dao;
  final Clock _clock;
  final RetentionSource _retention;
  final NexoLogger _logger;

  /// Stamps an absolute `expiresAt` at write time.
  ///
  /// An incoming item's own `expiresAt` is treated as an explicit override; a
  /// null one means "apply the configured retention", which is why storing
  /// something forever requires selecting [ClipboardRetention.forever] rather
  /// than merely omitting a deadline. Defaulting the other way would let a
  /// caller silently opt out of expiry.
  ///
  /// The deadline is computed once, here. Deriving it from the current setting
  /// at read time would mean lengthening retention resurrects items the user
  /// believed were already gone.
  @override
  Future<Result<void>> add(ClipboardItem item) {
    final stamped = item.expiresAt != null
        ? item
        : item.copyWith(expiresAt: _retention().expiryFor(item.createdAt));

    return guardStorage(
      'clipboard.add',
      () => _dao.add(stamped.toCompanion()),
      logger: _logger,
      // Deliberately no content in the log context (PRD §43).
      context: {'clipboardItemId': item.id, 'sensitive': item.isSensitive},
    );
  }

  @override
  Future<Result<List<ClipboardItem>>> recent({int limit = 50}) {
    if (limit <= 0) {
      return Future.value(
        Err(
          NexoFailure(
            code: FailureCode.storageFailure,
            message: 'recent() requires limit > 0',
            context: {'limit': limit},
          ),
        ),
      );
    }

    return guardStorage(
      'clipboard.recent',
      () async => (await _dao.recent(
        limit: limit,
        now: _clock.now(),
      )).map((row) => row.toDomain()).toList(growable: false),
      logger: _logger,
      context: {'limit': limit},
    );
  }

  @override
  Future<Result<void>> deleteExpired(DateTime olderThan) {
    return guardStorage(
      'clipboard.deleteExpired',
      () => _dao.deleteExpired(olderThan.toUtc()),
      logger: _logger,
      context: {'olderThan': olderThan.toUtc().toIso8601String()},
    );
  }

  /// Expiry is enforced twice, and deliberately so.
  ///
  /// The SQL predicate is bound once, when the stream is subscribed — drift
  /// re-runs a watched query on table changes, but with the variables it was
  /// built with. An item that expires *while* someone is watching would
  /// therefore still come back. Re-filtering each emission against a fresh
  /// clock reading closes that window without a timer.
  ///
  /// Consequence to be aware of: because SQL applies `limit` before the Dart
  /// filter, an emission can be shorter than `limit` while expired rows are
  /// still awaiting the sweeper. The next [deleteExpired] both removes them and
  /// triggers a fresh, full emission.
  @override
  Stream<List<ClipboardItem>> watchRecent({int limit = 50}) {
    return guardStream(
      _dao.watchRecent(limit: limit, now: _clock.now()),
      'clipboard.watchRecent',
      logger: _logger,
    ).map((rows) {
      final now = _clock.now();
      return rows
          .map((row) => row.toDomain())
          .where((item) => !item.isExpiredAt(now))
          .toList(growable: false);
    });
  }
}
