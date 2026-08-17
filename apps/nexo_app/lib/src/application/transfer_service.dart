import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';

/// Orchestrates transfers.
///
/// `nexo_network` moves bytes and knows nothing about persistence.
/// `nexo_data` persists and knows nothing about sockets. The transfer state
/// machine in `nexo_domain` is a pure function that knows about neither. This
/// service is where the three meet.
///
/// It owns one rule the others cannot enforce between them:
///
/// > **Every state change is written down before it is acted on.**
///
/// A transfer that exists only in memory disappears when the process does —
/// and on Android the process is killed routinely, ten seconds after the app
/// is cached. Persisting first is what makes resume possible at all.
final class TransferService {
  TransferService({
    required TransferTransport transport,
    required TransferRepository transfers,
    required String selfDeviceId,
    required Clock clock,
    required UlidGenerator ulid,
    NexoLogger logger = const NullLogger(),
  }) : _transport = transport,
       _transfers = transfers,
       _selfDeviceId = selfDeviceId,
       _clock = clock,
       _ulid = ulid,
       _logger = logger;

  final TransferTransport _transport;
  final TransferRepository _transfers;
  final String _selfDeviceId;
  final Clock _clock;
  final UlidGenerator _ulid;
  final NexoLogger _logger;

  StreamSubscription<IncomingTransferRequest>? _incoming;

  /// Text small enough to keep in the transfer record, so History can show it
  /// without opening a file. Larger payloads live on disk and History shows
  /// metadata only.
  static const maxInlineTextBytes = 64 * 1024;

  /// Begins accepting inbound transfers. Safe to call more than once.
  Future<Result<void>> start() async {
    final started = await _transport.start();
    if (started case Err(:final failure)) return Err(failure);

    await _incoming?.cancel();
    _incoming = _transport.incoming.listen(
      _handleIncoming,
      onError: (Object e, StackTrace s) => _logger.log(
        LogCategory.transfer,
        LogLevel.error,
        'Inbound transfer stream failed',
        error: e,
        stackTrace: s,
      ),
    );
    return okVoid;
  }

  Future<void> stop() async {
    await _incoming?.cancel();
    _incoming = null;
    await _transport.stop();
  }

  // ---------------------------------------------------------------------------
  // Sending
  // ---------------------------------------------------------------------------

  /// Sends a piece of text to a paired device.
  ///
  /// Returns as soon as the transfer is recorded and running; progress is
  /// observed through [watchActive] rather than by awaiting completion, so the
  /// UI can show a transfer that outlives the screen that started it.
  Future<Result<Transfer>> sendText({
    required PairedDevice to,
    required String text,
    TransferType type = TransferType.text,
  }) async {
    final bytes = utf8.encode(text);
    final now = _clock.now();

    final transfer = Transfer(
      // Sender-chosen ULID: unique without coordination, sorts by creation
      // time, and idempotent if the offer has to be retried.
      id: _ulid.generate(),
      senderDeviceId: _selfDeviceId,
      receiverDeviceId: to.deviceId,
      type: type,
      status: TransferStatus.created,
      transport: TransportType.localP2p,
      sizeBytes: bytes.length,
      checksum: Checksum.sha256(sha256.convert(bytes).toString()),
      metadata: TransferMetadata(
        mimeType: 'text/plain',
        extra: {if (bytes.length <= maxInlineTextBytes) 'text': text},
      ),
      createdAt: now,
    );

    final queued = _advance(transfer, const TransferQueued());
    if (queued case Err(:final failure)) return Err(failure);

    final saved = await _transfers.save(queued.valueOrNull!);
    if (saved case Err(:final failure)) return Err(failure);

    // Deliberately not awaited: the caller gets a record it can show
    // immediately, and the transfer proceeds independently of the UI.
    unawaited(_run(queued.valueOrNull!, to, bytes));
    return Ok(queued.valueOrNull!);
  }

  Future<void> _run(
    Transfer transfer,
    PairedDevice peer,
    List<int> bytes,
  ) async {
    var current = transfer;

    Future<bool> step(TransferEvent event) async {
      final next = _advance(current, event);
      if (next case Err(:final failure)) {
        _logger.failure(LogCategory.transfer, failure);
        return false;
      }
      current = next.valueOrNull!;
      final saved = await _transfers.save(current);
      if (saved case Err(:final failure)) {
        _logger.failure(LogCategory.transfer, failure);
        return false;
      }
      return true;
    }

    if (!await step(const PeerLookupStarted())) return;
    if (!await step(const PeerFound())) return;
    if (!await step(const OfferAccepted())) return;

    final sent = await _transport.send(
      transfer: current,
      peer: peer,
      // Called by the transport with the offset to resume from, so the same
      // path serves a first attempt and a resumed one.
      openPayload: (offset) => Stream.value(bytes.sublist(offset)),
      onProgress: (p) => unawaited(
        _transfers.recordProgress(p.transferId, p.bytesTransferred),
      ),
    );

    switch (sent) {
      case Err(:final failure):
        await step(TransferFailed(failure));
        _logger.failure(LogCategory.transfer, failure);
      case Ok():
        if (!await step(const VerificationStarted())) return;
        await step(const VerificationSucceeded());
        _logger.info(
          LogCategory.transfer,
          'Transfer completed',
          context: {'transferId': current.id, 'bytes': current.sizeBytes},
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Receiving
  // ---------------------------------------------------------------------------

  Future<void> _handleIncoming(IncomingTransferRequest request) async {
    final offer = request.offer;
    _logger.info(
      LogCategory.transfer,
      'Incoming transfer offered',
      context: {
        'transferId': offer.id,
        'from': request.from.deviceId,
        'type': offer.type.name,
        'bytes': offer.sizeBytes,
      },
    );

    // Recorded before it is accepted, so an interrupted receive leaves a trace
    // rather than vanishing.
    final saved = await _transfers.save(offer);
    if (saved case Err(:final failure)) {
      _logger.failure(LogCategory.transfer, failure);
      await request.reject(FailureCode.storageFailure);
      return;
    }

    final destination = await _destinationFor(offer);
    await request.accept(() => destination.openWrite());

    // The transport only opens the sink once the checksum verifies, so
    // reaching here means the payload is intact.
    final received = offer.copyWith(
      status: TransferStatus.completed,
      completedAt: _clock.now(),
      bytesTransferred: offer.sizeBytes,
    );

    // Text is read back so History can show it without opening a file. Guarded
    // by size: this is the one place a payload enters memory, and it must stay
    // bounded no matter what a peer claims.
    var enriched = received;
    if (_isTextual(offer.type) && offer.sizeBytes <= maxInlineTextBytes) {
      try {
        final text = await destination.readAsString();
        enriched = received.copyWith(
          metadata: TransferMetadata(
            fileName: received.metadata.fileName,
            mimeType: received.metadata.mimeType,
            extra: {...received.metadata.extra, 'text': text},
          ),
        );
      } on Object catch (e) {
        _logger.log(
          LogCategory.transfer,
          LogLevel.warning,
          'Received text could not be read back',
          error: e,
        );
      }
    }

    final stored = await _transfers.save(enriched);
    if (stored case Err(:final failure)) {
      _logger.failure(LogCategory.transfer, failure);
      return;
    }
    _logger.info(
      LogCategory.transfer,
      'Transfer received',
      context: {'transferId': offer.id, 'bytes': offer.sizeBytes},
    );
  }

  static bool _isTextual(TransferType type) =>
      type == TransferType.text ||
      type == TransferType.url ||
      type == TransferType.code ||
      type == TransferType.json;

  Future<File> _destinationFor(Transfer offer) async {
    final dir = Directory('${Directory.systemTemp.path}/nexo-received');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final name = offer.metadata.fileName ?? '${offer.id}.txt';
    return File('${dir.path}/$name');
  }

  Stream<List<Transfer>> watchActive() => _transfers.watchActive();
}

extension on TransferService {
  Result<Transfer> _advance(Transfer t, TransferEvent e) =>
      applyTransition(t, e, now: _clock.now());
}
