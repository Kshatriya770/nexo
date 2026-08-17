import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_network/nexo_network.dart';

/// Free space on the volume a transfer would land on.
///
/// `dart:io` cannot answer this at all — there is no `freeSpace` on `Directory`
/// or `FileSystemEntity` — which is why the transfer protocol's required test 7
/// ("a transfer larger than available disk space is rejected up front") had no
/// implementation behind it.
///
/// Neither platform call is the obvious one:
///
///  - **Android** uses `StorageManager.getAllocatableBytes()`, not
///    `File.getUsableSpace()`. The former includes space the system would
///    reclaim from other apps' caches if asked, which on a nearly-full phone is
///    routinely gigabytes more than `getUsableSpace` reports. Rejecting a
///    transfer that would in fact have fitted is a real failure, not a
///    conservative one.
///  - **macOS** uses `volumeAvailableCapacityForImportantUsageKey`, not
///    `volumeAvailableCapacityKey`. The plain key excludes purgeable space —
///    local Time Machine snapshots and cached iCloud files — and can under-report
///    by tens of gigabytes on a Mac with a full disk.
///
/// **Null means unknown, and unknown must never block a transfer.** A receiver
/// that cannot measure its disk is still better off attempting the write and
/// failing honestly than refusing every file. [LanTransferTransport] already
/// encodes that: it only rejects when it has a number.
final class PlatformDiskSpaceProbe implements DiskSpaceProbe {
  PlatformDiskSpaceProbe({
    required String path,
    @visibleForTesting MethodChannel? channel,
    NexoLogger logger = const NullLogger(),
  })  : _path = path,
        _channel = channel ?? const MethodChannel(channelName),
        _logger = logger;

  static const channelName = 'dev.nexo/storage';

  /// A directory on the volume being measured — the staging directory, in
  /// practice. Free space is a property of a volume, and a phone with an SD
  /// card or a Mac with an external disk has more than one.
  final String _path;
  final MethodChannel _channel;
  final NexoLogger _logger;

  @override
  Future<int?> freeBytes() async {
    try {
      final bytes = await _channel.invokeMethod<int>(
        'freeBytes',
        <String, Object?>{'path': _path},
      );
      if (bytes == null || bytes < 0) {
        _logger.warn(
          LogCategory.platform,
          'Free space is unknown; transfers will not be size-checked',
          context: {'path': _path},
        );
        return null;
      }
      return bytes;
    } on PlatformException catch (e, stack) {
      // Deliberately degraded to "unknown" rather than propagated. The caller's
      // contract is `int?`, and an exception here would abort an incoming
      // transfer that had every chance of succeeding.
      _logger.log(
        LogCategory.platform,
        LogLevel.warning,
        'Could not measure free space; transfers will not be size-checked',
        context: {'path': _path, 'code': e.code},
        error: e,
        stackTrace: stack,
      );
      return null;
    } on MissingPluginException catch (e, stack) {
      _logger.log(
        LogCategory.platform,
        LogLevel.warning,
        'No platform implementation for $channelName; free space is unknown',
        context: {'path': _path},
        error: e,
        stackTrace: stack,
      );
      return null;
    }
  }
}
