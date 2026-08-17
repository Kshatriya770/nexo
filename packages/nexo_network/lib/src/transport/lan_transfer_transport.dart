import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_security/nexo_security.dart';

import '../net/connection_candidates.dart';
import 'cancellation_token.dart';
import 'peer_address_resolver.dart';
import 'peer_authenticator.dart';
import 'retry_policy.dart';
import 'staging_store.dart';
import 'transfer_transport.dart';
import 'transfer_wire.dart';

/// Reports free space on the volume a transfer would land on.
///
/// `dart:io` cannot answer this, so the real implementation is a platform call
/// and lives in `nexo_platform`. Null means "unknown", and an unknown answer
/// must never block a transfer — a receiver that cannot measure its disk is
/// still better off attempting the write than refusing every file.
abstract interface class DiskSpaceProbe {
  Future<int?> freeBytes();
}

/// HTTP/1.1 over mutually-pinned TLS. The LAN transport (ADR-002).
///
/// Both devices run one of these. A transfer is always a push from sender to
/// receiver; either device may initiate.
///
/// Two things here are load-bearing and easy to break:
///
///  1. **[PeerAuthenticator] gates every request.** Dart cannot require a client
///     certificate during the handshake, so an anonymous client reaches the
///     handler. If that gate is bypassed anywhere, this is an open port.
///  2. **The listener is rebuilt when trust changes.** TLS trust anchors are
///     fixed at `SecurityContext` construction, so revocation only takes effect
///     when the listener restarts.
final class LanTransferTransport implements TransferTransport {
  LanTransferTransport({
    required DeviceIdentity identity,
    required String deviceName,
    required DevicePlatform platform,
    required PeerTrustProvider trust,
    required StagingStore staging,
    required Clock clock,
    int port = defaultTransferPort,
    PeerAddressResolver? resolver,
    RetryPolicy retryPolicy = const RetryPolicy(),
    DiskSpaceProbe? diskSpace,
    Duration offerDecisionTimeout = const Duration(seconds: 60),
    String appVersion = '0.1.0',
    NexoLogger logger = const NullLogger(),
  }) : _identity = identity,
       _deviceName = deviceName,
       _platform = platform,
       _trust = trust,
       _staging = staging,
       _clock = clock,
       _requestedPort = port,
       _resolver = resolver,
       _retryPolicy = retryPolicy,
       _diskSpace = diskSpace,
       _offerDecisionTimeout = offerDecisionTimeout,
       _appVersion = appVersion,
       _logger = logger,
       _authenticator = PeerAuthenticator(PeerTrustBundle(const []));

  static const defaultTransferPort = 53318;

  /// Bound on an offer body. The endpoint is authenticated, but a paired device
  /// with a bug should not be able to exhaust memory on its peer.
  static const maxControlBytes = 256 * 1024;

  static const _connectTimeout = Duration(seconds: 10);

  /// How many times a sender will adopt a receiver-supplied offset before
  /// giving up. An offset conflict is expected once; a peer that keeps moving
  /// the goalposts is a bug, and looping on it forever is worse than failing.
  static const _maxOffsetAdoptions = 3;

  final DeviceIdentity _identity;
  final String _deviceName;
  final DevicePlatform _platform;
  final PeerTrustProvider _trust;
  final StagingStore _staging;
  final Clock _clock;
  final int _requestedPort;
  final PeerAddressResolver? _resolver;
  final RetryPolicy _retryPolicy;
  final DiskSpaceProbe? _diskSpace;
  final Duration _offerDecisionTimeout;
  final String _appVersion;
  final NexoLogger _logger;
  final PeerAuthenticator _authenticator;

  final StreamController<IncomingTransferRequest> _incoming =
      StreamController<IncomingTransferRequest>.broadcast();
  final StreamController<NexoFailure> _failures =
      StreamController<NexoFailure>.broadcast();
  final Map<String, _InboundTransfer> _inbound = {};

  HttpServer? _server;
  StreamSubscription<void>? _trustSubscription;

  /// Fixed once bound so a trust rebuild does not move the port out from under
  /// peers that already know where to find this device.
  int? _boundPort;

  Future<void> _pendingTrustRebuild = Future<void>.value();

  @override
  TransportType get type => TransportType.localP2p;

  @override
  Stream<IncomingTransferRequest> get incoming => _incoming.stream;

  /// The port the listener is actually on. Zero before [start].
  int get boundPort => _boundPort ?? 0;

  /// Completes when any in-flight trust rebuild has finished.
  ///
  /// Yields one event-loop turn first, so a caller that has *just* published a
  /// trust change observes the rebuild that change triggers rather than the
  /// previous one — `PeerTrustProvider.changes` is delivered asynchronously, and
  /// without this the window between "revoked" and "listener restarted" is
  /// invisible from outside.
  Future<void> get trustSettled async {
    await Future<void>.delayed(Duration.zero);
    await _pendingTrustRebuild;
  }

  /// Failures that happen outside any single call — a listener that could not be
  /// rebuilt, most importantly.
  ///
  /// Without this the transport could quietly stop accepting connections after a
  /// revocation and nothing would ever say so (PRD §27 forbids swallowing).
  Stream<NexoFailure> get failures => _failures.stream;

  @override
  bool canHandle(Transfer transfer, PairedDevice peer) {
    if (transfer.transport != TransportType.localP2p) return false;
    // A revoked peer would fail at the TLS layer anyway. Refusing here means the
    // user gets a real answer instead of a handshake error.
    if (!peer.isTrusted) return false;
    return peer.certificatePem.isNotEmpty;
  }

  @override
  Future<Result<void>> start() async {
    if (_server != null) return okVoid;

    final bound = await _bind();
    if (bound case Err(:final failure)) return Err(failure);

    // Chained rather than replaced: two changes in quick succession must rebuild
    // one after the other, never concurrently onto the same port.
    _trustSubscription = _trust.changes.listen((_) {
      _pendingTrustRebuild = _pendingTrustRebuild.then(
        (_) => _rebuildForTrustChange(),
      );
    });
    return okVoid;
  }

  Future<Result<void>> _bind() async {
    final peers = await _trust.trustedPeers();
    final bundle = PeerTrustBundle(peers);
    _authenticator.bundle = bundle;

    final context = SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(_identity.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(_identity.privateKeyPem))
      // The default is TLS 1.2. ADR-002 requires this to be explicit.
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;

    final pem = bundle.toPemBundle();
    if (pem != null) {
      context
        // Without this the server aborts the handshake of any client that
        // presents a certificate, paired or not (spike finding F2).
        ..setTrustedCertificatesBytes(pem)
        // And without this the client is never asked for one, so every peer
        // would arrive anonymous and be rejected by the gate.
        ..setClientAuthoritiesBytes(pem);
    }
    // With no paired peers there is nothing to trust, so every client is
    // refused — by the handshake if it presents a certificate, by the gate if
    // it does not. Binding anyway keeps "not paired yet" a normal state rather
    // than a special case.

    try {
      final server = await HttpServer.bindSecure(
        InternetAddress.anyIPv4,
        _boundPort ?? _requestedPort,
        context,
        // NOT the same as requiring one. See PeerAuthenticator.
        requestClientCertificate: true,
      );
      _server = server;
      _boundPort = server.port;
      server.listen(
        (request) => unawaited(_handleRequest(request)),
        onError: (Object e, StackTrace s) => _logger.log(
          LogCategory.transfer,
          LogLevel.error,
          'Transfer listener error',
          error: e,
          stackTrace: s,
        ),
        cancelOnError: false,
      );
      _logger.info(
        LogCategory.transfer,
        'Transfer listener bound',
        context: {'port': server.port, 'trustedPeers': bundle.length},
      );
      return okVoid;
    } on Object catch (e, s) {
      return Err(
        NexoFailure(
          code: FailureCode.networkPermissionDenied,
          message: 'Could not bind the transfer listener',
          cause: e,
          stackTrace: s,
        ),
      );
    }
  }

  /// Rebuilds the listener so a pairing or revocation actually takes effect.
  ///
  /// In-flight transfers on the old listener are cut. That is the correct
  /// trade: a revocation that waits politely for the revoked device to finish
  /// is not a revocation.
  Future<void> _rebuildForTrustChange() async {
    final old = _server;
    _server = null;
    if (old != null) await old.close(force: true);

    // The port was just released; on some systems it takes a moment to become
    // bindable again. A listener that fails to come back is a device that has
    // silently stopped accepting transfers, so this is worth a few retries.
    for (var attempt = 0; attempt < 3; attempt++) {
      final rebound = await _bind();
      if (rebound case Ok()) return;
      if (attempt == 2) {
        final failure = rebound.failureOrNull!;
        _logger.failure(LogCategory.transfer, failure);
        _failures.add(failure);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  @override
  Future<void> stop() async {
    await _trustSubscription?.cancel();
    _trustSubscription = null;
    final server = _server;
    _server = null;
    if (server != null) await server.close(force: true);
  }

  /// Releases everything. The transport cannot be restarted afterwards.
  Future<void> dispose() async {
    await stop();
    await _incoming.close();
    await _failures.close();
  }

  // ================================================================ receiving

  Future<void> _handleRequest(HttpRequest request) async {
    // THE gate. Nothing below this line runs for an unauthenticated peer, and
    // there is deliberately no other way into a handler.
    final peer = _authenticator.authenticate(request);
    if (peer == null) {
      _logger.warn(
        LogCategory.security,
        'Rejected an unauthenticated peer',
        context: {'path': request.uri.path},
      );
      // Deliberately says nothing about this device. An unauthenticated caller
      // learns only that it was refused.
      await _respond(
        request,
        HttpStatus.unauthorized,
        TransferWire.error(FailureCode.peerNotPaired),
      );
      return;
    }

    try {
      await _route(request, peer);
    } on Object catch (e, s) {
      _logger.log(
        LogCategory.transfer,
        LogLevel.error,
        'Request handler failed',
        error: e,
        stackTrace: s,
      );
      await _respond(
        request,
        HttpStatus.internalServerError,
        TransferWire.error(FailureCode.unknown),
      );
    }
  }

  Future<void> _route(HttpRequest request, PairedDevice peer) async {
    final path = request.uri.path;
    if (!path.startsWith(TransferWire.pathPrefix)) {
      await _respond(
        request,
        HttpStatus.notFound,
        TransferWire.error('not_found'),
      );
      return;
    }

    final rest = path.substring(TransferWire.pathPrefix.length);
    final segments = rest
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList(growable: false);

    if (segments.length == 1 &&
        segments[0] == 'info' &&
        request.method == 'GET') {
      await _respond(request, HttpStatus.ok, {
        'deviceId': _identity.deviceId,
        'name': _deviceName,
        'platform': _platform.wire,
        'appVersion': _appVersion,
        'protocolVersions': [TransferWire.protocolVersion],
        'capabilities': {
          'maxInlineBytes': TransferWire.maxInlineBytes,
          'resume': true,
        },
      });
      return;
    }

    if (segments.isNotEmpty && segments[0] == 'transfers') {
      if (segments.length == 1 && request.method == 'POST') {
        await _handleOffer(request, peer);
        return;
      }
      if (segments.length == 2) {
        final id = segments[1];
        switch (request.method) {
          case 'GET':
            await _handleStatus(request, id);
            return;
          case 'DELETE':
            await _handleCancel(request, id);
            return;
        }
      }
      if (segments.length == 3 && segments[1].isNotEmpty) {
        final id = segments[1];
        if (segments[2] == 'data' && request.method == 'PUT') {
          await _handleData(request, id);
          return;
        }
        if (segments[2] == 'complete' && request.method == 'POST') {
          await _handleComplete(request, id);
          return;
        }
      }
    }

    await _respond(
      request,
      HttpStatus.notFound,
      TransferWire.error('not_found'),
    );
  }

  Future<void> _handleOffer(HttpRequest request, PairedDevice peer) async {
    final body = await _readJson(request);
    if (body == null) {
      await _respond(
        request,
        HttpStatus.badRequest,
        TransferWire.error('malformed_offer'),
      );
      return;
    }

    final offer = TransferWire.decodeOffer(
      body,
      senderDeviceId: peer.deviceId,
      receiverDeviceId: _identity.deviceId,
      now: _clock.now(),
    );
    if (offer == null) {
      await _respond(
        request,
        HttpStatus.badRequest,
        TransferWire.error('malformed_offer'),
      );
      return;
    }

    // Idempotent by transfer id: re-offering after an ambiguous network failure
    // returns the current state instead of starting a second transfer.
    final existing = _inbound[offer.id];
    if (existing != null) {
      await _respond(
        request,
        HttpStatus.created,
        TransferWire.accepted(await _staging.bytesReceived(offer.id)),
      );
      return;
    }

    if (offer.sizeBytes >= 0) {
      final free = await _diskSpace?.freeBytes();
      final alreadyStaged = await _staging.bytesReceived(offer.id);
      if (free != null && free < offer.sizeBytes - alreadyStaged) {
        await _respond(
          request,
          HttpStatus.forbidden,
          TransferWire.rejected('INSUFFICIENT_SPACE'),
        );
        return;
      }
    }

    final pending = _PendingIncoming(offer: offer, from: peer);
    _incoming.add(pending);

    final decision = await pending.decision.future.timeout(
      _offerDecisionTimeout,
      onTimeout: () => const _Rejected('REJECTED_BY_USER'),
    );

    switch (decision) {
      case _Rejected(:final reasonCode):
        await _staging.discard(offer.id);
        await _respond(
          request,
          HttpStatus.forbidden,
          TransferWire.rejected(reasonCode),
        );
      case _Accepted(:final openSink, :final resumeFrom):
        // The receiver may claim fewer bytes than are staged; it may never
        // claim more, or the sender would skip bytes that never arrived.
        await _staging.rewindTo(offer.id, resumeFrom);
        _inbound[offer.id] = _InboundTransfer(
          offer: offer,
          peer: peer,
          openSink: openSink,
          pending: pending,
        );
        await _respond(
          request,
          HttpStatus.created,
          TransferWire.accepted(await _staging.bytesReceived(offer.id)),
        );
    }
  }

  Future<void> _handleStatus(HttpRequest request, String id) async {
    await _respond(
      request,
      HttpStatus.ok,
      TransferWire.status(id, await _staging.bytesReceived(id)),
    );
  }

  Future<void> _handleData(HttpRequest request, String id) async {
    final inbound = _inbound[id];
    if (inbound == null) {
      await _respond(
        request,
        HttpStatus.notFound,
        TransferWire.error('unknown_transfer'),
      );
      return;
    }

    final rawOffset = request.headers.value(TransferWire.offsetHeader);
    final offset = int.tryParse(rawOffset ?? '');
    if (offset == null || offset < 0) {
      await _respond(
        request,
        HttpStatus.badRequest,
        TransferWire.error('missing_offset'),
      );
      return;
    }

    // `request` is a Stream<Uint8List>; this never accumulates the body.
    final appended = await _staging.append(id, offset, request);

    switch (appended) {
      case Ok():
        await _respond(
          request,
          HttpStatus.ok,
          TransferWire.status(id, appended.value),
        );
      case Err(:final failure)
          when failure.code == FailureCode.transferOffsetConflict:
        // Expected, not an error: the sender adopts our offset and continues.
        await _respond(
          request,
          HttpStatus.conflict,
          TransferWire.offsetConflict(
            failure.context['expectedOffset']! as int,
          ),
        );
      case Err(:final failure):
        _logger.failure(LogCategory.transfer, failure);
        await _respond(
          request,
          HttpStatus.internalServerError,
          TransferWire.error(failure.code),
        );
    }
  }

  Future<void> _handleComplete(HttpRequest request, String id) async {
    final inbound = _inbound[id];
    if (inbound == null) {
      await _respond(
        request,
        HttpStatus.notFound,
        TransferWire.error('unknown_transfer'),
      );
      return;
    }

    final body = await _readJson(request) ?? const <String, Object?>{};
    final declared = _checksumFrom(body) ?? inbound.offer.checksum;

    // With no checksum from either side there is nothing to verify against. The
    // protocol only permits this when the size was unknown too.
    final verified = declared == null
        ? await _staging.computeChecksum(id)
        : await _staging.verify(id, declared);

    if (verified case Err(:final failure)) {
      await _staging.discard(id);
      _inbound.remove(id);
      inbound.pending.fail(failure);
      _logger.failure(LogCategory.transfer, failure);
      await _respond(
        request,
        failure.code == FailureCode.transferChecksumMismatch
            ? HttpStatus.unprocessableEntity
            : HttpStatus.internalServerError,
        TransferWire.error(failure.code),
      );
      return;
    }

    // Only now is the destination touched. A transfer that failed verification
    // never creates a file at all.
    final delivered = await _staging.deliver(id, inbound.openSink);
    if (delivered case Err(:final failure)) {
      _inbound.remove(id);
      inbound.pending.fail(failure);
      await _respond(
        request,
        HttpStatus.internalServerError,
        TransferWire.error(failure.code),
      );
      return;
    }

    _inbound.remove(id);
    inbound.pending.succeed();
    _logger.info(
      LogCategory.transfer,
      'Transfer received',
      context: {'transferId': id, 'from': inbound.peer.deviceId},
    );
    await _respond(
      request,
      HttpStatus.ok,
      TransferWire.completed(verified.valueOrNull!),
    );
  }

  Future<void> _handleCancel(HttpRequest request, String id) async {
    final inbound = _inbound.remove(id);
    await _staging.discard(id);
    inbound?.pending.fail(CancellationToken.failure);
    await _respond(request, HttpStatus.ok, {'status': 'CANCELLED'});
  }

  Future<Map<String, Object?>?> _readJson(HttpRequest request) async {
    final bytes = <int>[];
    try {
      await for (final chunk in request) {
        bytes.addAll(chunk);
        if (bytes.length > maxControlBytes) return null;
      }
      if (bytes.isEmpty) return null;
      final decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map<String, Object?> ? decoded : null;
    } on Object {
      return null;
    }
  }

  static Checksum? _checksumFrom(Map<String, Object?> json) {
    final raw = json['checksum'];
    if (raw is! Map<String, Object?>) return null;
    final algorithm = raw['algorithm'];
    final value = raw['value'];
    if (algorithm is! String || value is! String) return null;
    return Checksum(algorithm: algorithm, value: value.toLowerCase());
  }

  Future<void> _respond(
    HttpRequest request,
    int status,
    Map<String, Object?> body,
  ) async {
    try {
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await request.response.close();
    } on Object {
      // The peer hung up before we answered. There is nothing useful to do and
      // nothing to report to the user.
    }
  }

  // ================================================================== sending

  @override
  Future<Result<void>> send({
    required Transfer transfer,
    required PairedDevice peer,
    required Stream<List<int>> Function(int offset) openPayload,
    required void Function(TransferProgress) onProgress,
    CancellationToken? cancel,
  }) async {
    if (cancel?.isCancelled ?? false) {
      return const Err(CancellationToken.failure);
    }

    if (!canHandle(transfer, peer)) {
      return Err(
        NexoFailure(
          code: peer.isTrusted
              ? FailureCode.platformUnsupported
              : FailureCode.peerRevoked,
          message: 'This transport cannot carry that transfer',
          context: {'transferId': transfer.id},
        ),
      );
    }

    NexoFailure? last;
    for (var attempt = 0; attempt < _retryPolicy.maxAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(_retryPolicy.delayForAttempt(attempt - 1));
        if (cancel?.isCancelled ?? false) {
          return const Err(CancellationToken.failure);
        }
      }

      final result = await _attemptSend(
        transfer,
        peer,
        openPayload,
        onProgress,
        cancel,
      );
      if (result case Ok()) return result;

      last = result.failureOrNull!;
      if (!_retryPolicy.shouldRetry(attempt: attempt, failure: last)) break;
      _logger.warn(
        LogCategory.transfer,
        'Retrying transfer',
        context: {'transferId': transfer.id, 'attempt': attempt + 1},
      );
    }
    return Err(last!);
  }

  Future<Result<void>> _attemptSend(
    Transfer transfer,
    PairedDevice peer,
    Stream<List<int>> Function(int offset) openPayload,
    void Function(TransferProgress) onProgress,
    CancellationToken? cancel,
  ) async {
    final located = await _locate(peer);
    if (located case Err(:final failure)) return Err(failure);

    final address = located.valueOrNull!;
    final client = _clientFor(peer);

    try {
      final accepted = await _offer(client, address, transfer);
      if (accepted case Err(:final failure)) return Err(failure);

      var offset = accepted.valueOrNull!;
      for (var adoption = 0; adoption <= _maxOffsetAdoptions; adoption++) {
        cancel?.throwIfCancelled();

        final sent = await _sendData(
          client,
          address,
          transfer,
          offset,
          openPayload,
          onProgress,
          cancel,
        );

        if (sent case Ok()) {
          // Awaited, not returned: the `finally` below force-closes the client,
          // and returning the future would race the completion request against
          // its own socket being torn down.
          return await _complete(client, address, transfer);
        }

        final failure = sent.failureOrNull!;
        if (failure.code != FailureCode.transferOffsetConflict) {
          return Err(failure);
        }
        // The receiver knows what it actually holds; adopt its offset.
        offset = failure.context['expectedOffset']! as int;
        _logger.info(
          LogCategory.transfer,
          'Adopting the receiver\'s offset',
          context: {'transferId': transfer.id, 'offset': offset},
        );
      }

      return Err(
        NexoFailure(
          code: FailureCode.transferOffsetConflict,
          message: 'The receiver kept changing the offset it wanted',
          context: {'transferId': transfer.id},
        ),
      );
    } on TransferCancelledException {
      await _cancelRemote(client, address, transfer.id);
      return const Err(CancellationToken.failure);
    } on Object catch (e, s) {
      return Err(_asFailure(e, s, address));
    } finally {
      client.close(force: true);
    }
  }

  Future<Result<_PeerEndpoint>> _locate(PairedDevice peer) async {
    final resolver = _resolver;
    if (resolver == null) {
      return const Err(
        NexoFailure(
          code: FailureCode.discoveryUnavailable,
          message: 'No way to locate peers is configured',
          isRetryable: false,
        ),
      );
    }

    final resolved = await resolver.resolve(peer.deviceId);
    if (resolved case Err(:final failure)) return Err(failure);

    final device = resolved.valueOrNull!;
    final candidates = connectionCandidates(device.addresses);
    if (candidates.isEmpty) {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'The peer advertises no address this device can reach',
          isRetryable: true,
          context: {'deviceId': peer.deviceId},
        ),
      );
    }
    return Ok(_PeerEndpoint(candidates.first, device.port));
  }

  HttpClient _clientFor(PairedDevice peer) {
    final context = SecurityContext(withTrustedRoots: false)
      // We present our own certificate: the peer authenticates us by it.
      ..useCertificateChainBytes(utf8.encode(_identity.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(_identity.privateKeyPem))
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;

    return HttpClient(context: context)
      ..connectionTimeout = _connectTimeout
      // Pinning, exactly as in pairing: the OS trust store has no useful opinion
      // about a self-signed device certificate.
      ..badCertificateCallback = (certificate, host, port) =>
          DeviceFingerprint.fromCertificateDer(certificate.der) ==
          peer.deviceId;
  }

  Future<Result<int>> _offer(
    HttpClient client,
    _PeerEndpoint address,
    Transfer transfer,
  ) async {
    final request = await client.postUrl(address.uri('/transfers'));
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(TransferWire.encodeOffer(transfer)));
    final response = await request.close();
    final body = await _readResponseJson(response);

    if (response.statusCode == HttpStatus.forbidden) {
      final reason = body?['reason'];
      return Err(
        NexoFailure(
          code: switch (reason) {
            'INSUFFICIENT_SPACE' => FailureCode.transferInsufficientSpace,
            'TOO_LARGE' => FailureCode.transferTooLarge,
            'UNSUPPORTED_TYPE' => FailureCode.transferUnsupportedType,
            _ => FailureCode.transferRejected,
          },
          message: 'The peer declined this transfer',
          context: {'transferId': transfer.id, 'reason': '$reason'},
        ),
      );
    }

    if (response.statusCode != HttpStatus.created &&
        response.statusCode != HttpStatus.ok) {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message:
              'The peer answered the offer with HTTP ${response.statusCode}',
          isRetryable: true,
          context: {'transferId': transfer.id},
        ),
      );
    }

    final resumeOffset = body?['resumeOffset'];
    return Ok(resumeOffset is int ? resumeOffset : 0);
  }

  Future<Result<void>> _sendData(
    HttpClient client,
    _PeerEndpoint address,
    Transfer transfer,
    int offset,
    Stream<List<int>> Function(int offset) openPayload,
    void Function(TransferProgress) onProgress,
    CancellationToken? cancel,
  ) async {
    final request = await client.putUrl(
      address.uri('/transfers/${transfer.id}/data'),
    );
    request.headers
      ..contentType = ContentType.binary
      ..set(TransferWire.offsetHeader, '$offset');

    if (transfer.sizeBytes >= 0) {
      request.contentLength = transfer.sizeBytes - offset;
    } else {
      // Unknown length: chunked encoding, which is the whole reason the protocol
      // permits a null size.
      request.headers.chunkedTransferEncoding = true;
    }

    final started = _clock.now();
    var sent = offset;

    // Streamed straight from the source to the socket. Nothing here holds more
    // than one chunk, whatever the file size.
    await request.addStream(
      openPayload(offset).map((chunk) {
        cancel?.throwIfCancelled();
        sent += chunk.length;
        final elapsed = _clock.now().difference(started).inMilliseconds;
        onProgress(
          TransferProgress(
            transferId: transfer.id,
            bytesTransferred: sent,
            totalBytes: transfer.sizeBytes,
            bytesPerSecond: elapsed <= 0
                ? 0
                : ((sent - offset) * 1000) ~/ elapsed,
          ),
        );
        return chunk;
      }),
    );

    final response = await request.close();
    final body = await _readResponseJson(response);

    if (response.statusCode == HttpStatus.conflict) {
      final expected = body?['expectedOffset'];
      return Err(
        NexoFailure(
          code: FailureCode.transferOffsetConflict,
          message: 'The receiver is at a different offset',
          context: {'expectedOffset': expected is int ? expected : 0},
        ),
      );
    }

    if (response.statusCode != HttpStatus.ok) {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message:
              'The receiver answered the data stream with '
              'HTTP ${response.statusCode}',
          isRetryable: true,
          context: {'transferId': transfer.id},
        ),
      );
    }
    return okVoid;
  }

  Future<Result<void>> _complete(
    HttpClient client,
    _PeerEndpoint address,
    Transfer transfer,
  ) async {
    final request = await client.postUrl(
      address.uri('/transfers/${transfer.id}/complete'),
    );
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        if (transfer.checksum != null)
          'checksum': {
            'algorithm': transfer.checksum!.algorithm,
            'value': transfer.checksum!.value,
          },
      }),
    );

    final response = await request.close();
    await _readResponseJson(response);

    if (response.statusCode == HttpStatus.unprocessableEntity) {
      return Err(
        NexoFailure(
          code: FailureCode.transferChecksumMismatch,
          message: 'The receiver could not verify what it received',
          context: {'transferId': transfer.id},
        ),
      );
    }
    if (response.statusCode != HttpStatus.ok) {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message:
              'The receiver answered completion with '
              'HTTP ${response.statusCode}',
          isRetryable: true,
          context: {'transferId': transfer.id},
        ),
      );
    }
    return okVoid;
  }

  Future<void> _cancelRemote(
    HttpClient client,
    _PeerEndpoint address,
    String transferId,
  ) async {
    try {
      final request = await client.deleteUrl(
        address.uri('/transfers/$transferId'),
      );
      await (await request.close()).drain<void>();
    } on Object {
      // Best effort. The receiver expires staged bytes on its own, and failing
      // to tell it must not turn a cancellation into an error.
    }
  }

  Future<Map<String, Object?>?> _readResponseJson(
    HttpClientResponse response,
  ) async {
    try {
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > maxControlBytes) return null;
      }
      if (bytes.isEmpty) return null;
      final decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map<String, Object?> ? decoded : null;
    } on Object {
      return null;
    }
  }

  NexoFailure _asFailure(
    Object error,
    StackTrace stack,
    _PeerEndpoint address,
  ) {
    return switch (error) {
      HandshakeException() => NexoFailure(
        code: FailureCode.peerNotPaired,
        message:
            'The peer refused this device, or presented an unexpected '
            'certificate',
        cause: error,
        stackTrace: stack,
      ),
      _ => NexoFailure(
        code: FailureCode.peerUnreachable,
        message: 'Could not reach the peer at ${address.host}:${address.port}',
        isRetryable: true,
        cause: error,
        stackTrace: stack,
      ),
    };
  }
}

final class _PeerEndpoint {
  const _PeerEndpoint(this.host, this.port);

  final String host;
  final int port;

  Uri uri(String path) => Uri(
    scheme: 'https',
    host: host,
    port: port,
    path: '${TransferWire.pathPrefix}$path',
  );
}

final class _InboundTransfer {
  _InboundTransfer({
    required this.offer,
    required this.peer,
    required this.openSink,
    required this.pending,
  });

  final Transfer offer;
  final PairedDevice peer;
  final IOSink Function() openSink;
  final _PendingIncoming pending;
}

sealed class _Decision {
  const _Decision();
}

final class _Accepted extends _Decision {
  const _Accepted(this.openSink, this.resumeFrom);
  final IOSink Function() openSink;
  final int resumeFrom;
}

final class _Rejected extends _Decision {
  const _Rejected(this.reasonCode);
  final String reasonCode;
}

final class _PendingIncoming implements IncomingTransferRequest {
  _PendingIncoming({required this.offer, required this.from}) {
    // A failed transfer is reported through `completed`, but the application is
    // not obliged to listen — it may be watching the send result instead. Without
    // this, an unobserved failure surfaces as an unhandled async error and takes
    // down the zone.
    _completed.future.ignore();
  }

  @override
  final Transfer offer;

  @override
  final PairedDevice from;

  final Completer<_Decision> decision = Completer<_Decision>();
  final Completer<void> _completed = Completer<void>();

  @override
  Future<void> get completed => _completed.future;

  @override
  Future<void> accept(IOSink Function() openSink, {int resumeFrom = 0}) async {
    if (decision.isCompleted) return;
    decision.complete(_Accepted(openSink, resumeFrom));
  }

  @override
  Future<void> reject(String reasonCode) async {
    if (decision.isCompleted) return;
    decision.complete(_Rejected(reasonCode));
    fail(
      NexoFailure(
        code: FailureCode.transferRejected,
        message: 'This device declined the transfer',
        context: {'reason': reasonCode},
      ),
    );
  }

  void succeed() {
    if (!_completed.isCompleted) _completed.complete();
  }

  void fail(NexoFailure failure) {
    if (!_completed.isCompleted) _completed.completeError(failure);
  }
}
