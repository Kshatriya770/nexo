import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// Where inbound bytes live until they are proven correct.
///
/// Every inbound transfer is written to `<id>.part` and handed to its
/// destination only once its checksum verifies. That ordering is the whole
/// point: a corrupted transfer must never produce a destination file at all, and
/// a resumed transfer must never be assembled from two different senders'
/// bytes.
///
/// Nothing here ever holds a payload in memory. Every path is a stream.
final class StagingStore {
  StagingStore(this._directory);

  /// How often the staged byte count is forced to disk. The protocol allows
  /// losing at most this much work to a crash; larger means fewer syncs and a
  /// more expensive crash.
  static const flushEveryBytes = 8 * 1024 * 1024;

  final Directory _directory;

  /// Bytes durably staged for [transferId].
  ///
  /// This is the number the protocol calls `bytesReceived`, and it is what
  /// resume is negotiated against. It may lag what was actually written; it must
  /// never exceed it, or a resumed transfer would skip bytes and silently
  /// corrupt the file.
  Future<int> bytesReceived(String transferId) async {
    final file = _partFileOrNull(transferId);
    if (file == null || !file.existsSync()) return 0;
    return file.length();
  }

  /// Appends [data] at [offset].
  ///
  /// Returns the new total, or [FailureCode.transferOffsetConflict] if [offset]
  /// is not exactly what is already staged. Silently accepting a mismatched
  /// offset would leave a hole or a duplicated range in the file and produce a
  /// checksum failure much later, with nothing pointing at the cause.
  Future<Result<int>> append(
    String transferId,
    int offset,
    Stream<List<int>> data, {
    void Function(int totalBytes)? onProgress,
  }) async {
    final file = _partFileOrNull(transferId);
    if (file == null) return _rejectedId(transferId);

    final staged = await bytesReceived(transferId);
    if (offset != staged) {
      return Err(
        NexoFailure(
          code: FailureCode.transferOffsetConflict,
          message: 'Expected offset $staged but the sender is at $offset',
          // The sender adopts this and continues — the protocol treats an offset
          // conflict as expected, not as an error.
          context: {'expectedOffset': staged, 'offeredOffset': offset},
        ),
      );
    }

    await _directory.create(recursive: true);
    final sink = file.openWrite(mode: FileMode.append);
    var total = staged;
    var sinceFlush = 0;

    try {
      await for (final chunk in data) {
        sink.add(chunk);
        total += chunk.length;
        sinceFlush += chunk.length;
        if (sinceFlush >= flushEveryBytes) {
          await sink.flush();
          sinceFlush = 0;
        }
        onProgress?.call(total);
      }
      await sink.flush();
      return Ok(total);
    } on Object catch (e, s) {
      return Err(
        NexoFailure(
          code: FailureCode.storageFailure,
          message: 'Could not stage bytes for $transferId',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    } finally {
      await sink.close();
    }
  }

  /// Hashes the staged bytes.
  ///
  /// Computed by re-reading the file rather than kept incrementally as bytes
  /// arrive, because a resumed transfer would otherwise need the hash state from
  /// a previous process — which cannot be reconstructed. One extra pass is a
  /// cheap price for resume that actually works.
  Future<Result<Checksum>> computeChecksum(String transferId) async {
    final file = _partFileOrNull(transferId);
    if (file == null) return _rejectedId(transferId);
    if (!file.existsSync()) {
      return Err(_missing(transferId));
    }

    try {
      final digest = await sha256.bind(file.openRead()).first;
      return Ok(Checksum.sha256(digest.toString()));
    } on Object catch (e, s) {
      return Err(
        NexoFailure(
          code: FailureCode.storageFailure,
          message: 'Could not read staged bytes for $transferId',
          cause: e,
          stackTrace: s,
        ),
      );
    }
  }

  /// Compares the staged bytes against what the sender said to expect.
  Future<Result<Checksum>> verify(String transferId, Checksum expected) async {
    final computed = await computeChecksum(transferId);
    if (computed case Err()) return computed;

    final actual = computed.valueOrNull!;
    if (!actual.matches(expected)) {
      return Err(
        NexoFailure(
          code: FailureCode.transferChecksumMismatch,
          message: 'Staged bytes do not match the checksum the sender declared',
          context: {'transferId': transferId},
        ),
      );
    }
    return Ok(actual);
  }

  /// Hands the verified bytes to their destination.
  ///
  /// [openSink] is called **only here** — that is what guarantees the protocol's
  /// rule that a corrupted transfer never produces a destination file. Call this
  /// after [verify] succeeds and never before.
  Future<Result<void>> deliver(
    String transferId,
    IOSink Function() openSink,
  ) async {
    final file = _partFileOrNull(transferId);
    if (file == null) return _rejectedId(transferId);
    if (!file.existsSync()) return Err(_missing(transferId));

    IOSink? sink;
    try {
      sink = openSink();
      // Streamed, not read into memory: this runs for multi-gigabyte files.
      await sink.addStream(file.openRead(0, null));
      await sink.flush();
      await sink.close();
      sink = null;
      await file.delete();
      return okVoid;
    } on Object catch (e, s) {
      // Leave the staged file in place. It is the only copy of the payload, and
      // a destination that failed to open is exactly the case where the user
      // will want to retry rather than re-transfer.
      try {
        await sink?.close();
      } on Object {
        // Already failing; the close error tells us nothing new.
      }
      return Err(
        NexoFailure(
          code: FailureCode.storageFailure,
          message: 'Could not write the received bytes to their destination',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    }
  }

  /// Discards everything staged for [transferId]. Safe to call twice.
  Future<void> discard(String transferId) async {
    final file = _partFileOrNull(transferId);
    if (file == null || !file.existsSync()) return;
    try {
      await file.delete();
    } on FileSystemException {
      // A staging file we cannot remove is not worth failing a transfer over;
      // it will be cleaned up with the directory.
    }
  }

  /// Shrinks the staged file to [length].
  ///
  /// Only ever shrinks. The receiver must never claim bytes it does not hold,
  /// so a request to grow is ignored rather than honoured.
  Future<void> rewindTo(String transferId, int length) async {
    final file = _partFileOrNull(transferId);
    if (file == null || !file.existsSync()) return;
    final current = await file.length();
    if (length >= current || length < 0) return;

    final handle = await file.open(mode: FileMode.append);
    try {
      await handle.truncate(length);
    } finally {
      await handle.close();
    }
  }

  /// Test and diagnostic helper: the staged bytes as text.
  ///
  /// Only sound for small payloads; nothing on a transfer path may call it.
  Future<String> readStaged(String transferId) async {
    final file = _partFileOrNull(transferId);
    if (file == null || !file.existsSync()) return '';
    return utf8.decode(await file.readAsBytes());
  }

  /// Resolves the staging file, or null if [transferId] is not a plain id.
  ///
  /// Transfer ids arrive from the network. They are supposed to be ULIDs, but a
  /// peer is free to send anything, and `../../` in a filename would let an
  /// authenticated peer write outside the staging directory.
  File? _partFileOrNull(String transferId) {
    if (transferId.isEmpty) return null;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(transferId)) return null;
    return File('${_directory.path}${Platform.pathSeparator}$transferId.part');
  }

  Err<T> _rejectedId<T>(String transferId) => Err(
    NexoFailure(
      code: FailureCode.storageFailure,
      message: 'Refusing a transfer id that is not a plain identifier',
      context: {'length': transferId.length},
    ),
  );

  NexoFailure _missing(String transferId) => NexoFailure(
    code: FailureCode.storageFailure,
    message: 'Nothing is staged for this transfer',
    context: {'transferId': transferId},
  );

  /// Total bytes currently staged. Used to report how much disk a paused set of
  /// transfers is holding.
  Future<int> stagedBytes() async {
    if (!_directory.existsSync()) return 0;
    var total = 0;
    await for (final entity in _directory.list()) {
      if (entity is File && entity.path.endsWith('.part')) {
        total += await entity.length();
      }
    }
    return total;
  }
}
