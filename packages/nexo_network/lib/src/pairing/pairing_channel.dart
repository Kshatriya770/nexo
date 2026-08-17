import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_security/nexo_security.dart';

import '../net/connection_candidates.dart';
import 'pairing_invitation.dart';
import 'pairing_token.dart';
import 'short_auth_string.dart';

/// What both devices end up with when pairing succeeds.
final class PairingResult {
  const PairingResult({required this.peer, required this.shortAuthString});

  /// The peer, with the certificate that will go into the TLS trust bundle.
  final PairedDevice peer;

  /// Six characters both devices display so the user *may* confirm they match.
  /// Never used to make a decision in code — see [shortAuthString].
  final String shortAuthString;

  @override
  String toString() => 'PairingResult(${peer.deviceId}, $shortAuthString)';
}

/// The ephemeral pairing channel.
///
/// Separate from `TransferTransport` because it deliberately does **not**
/// request a client certificate: a device being paired for the first time is by
/// definition absent from the trust bundle, so its handshake against the normal
/// listener would abort before any application code ran (ADR-004).
abstract interface class PairingChannel {
  /// Host side: opens the window and returns the payload to encode into a QR.
  Future<Result<PairingInvitation>> host({Duration validity});

  /// Fires when a joiner successfully redeems the token.
  Stream<PairingResult> get completions;

  Future<void> cancelHosting();

  /// Joiner side: redeems a scanned invitation.
  Future<Result<PairingResult>> join(PairingInvitation invitation);
}

/// TLS implementation of [PairingChannel].
///
/// Security rests on two independent legs, and both must hold:
///
///  * the **joiner authenticates the host** by pinning the certificate
///    fingerprint carried in the QR, which makes a man-in-the-middle impossible;
///  * the **host authenticates the joiner** by possession of a single-use token
///    that could only have come from looking at the screen.
final class TlsPairingChannel implements PairingChannel {
  TlsPairingChannel({
    required DeviceIdentity identity,
    required String deviceName,
    required DevicePlatform platform,
    required Clock clock,
    int port = defaultPairingPort,
    Future<List<String>> Function()? localAddresses,
    NexoLogger logger = const NullLogger(),
    Random? random,
  }) : _identity = identity,
       _deviceName = deviceName,
       _platform = platform,
       _clock = clock,
       _port = port,
       _localAddresses = localAddresses ?? _enumerateLocalAddresses,
       _logger = logger,
       _vault = PairingTokenVault(clock: clock, random: random);

  /// One above the transfer port, so a firewall rule covering the pair is easy
  /// to describe.
  static const defaultPairingPort = 53319;

  static const claimPath = '/nexo/pair/v1/claim';

  /// The claim endpoint is unauthenticated by construction — anything on the LAN
  /// can post to it while the window is open. Bounding the body is what stops a
  /// stranger from making the host allocate until it dies.
  static const maxClaimBytes = 64 * 1024;

  static const _connectTimeout = Duration(seconds: 5);

  final DeviceIdentity _identity;
  final String _deviceName;
  final DevicePlatform _platform;
  final Clock _clock;
  final int _port;
  final Future<List<String>> Function() _localAddresses;
  final NexoLogger _logger;
  final PairingTokenVault _vault;

  final StreamController<PairingResult> _completions =
      StreamController<PairingResult>.broadcast();

  HttpServer? _server;
  Timer? _windowTimer;

  @override
  Stream<PairingResult> get completions => _completions.stream;

  bool get isHosting => _server != null;

  @override
  Future<Result<PairingInvitation>> host({
    Duration validity = const Duration(seconds: 120),
  }) async {
    // Opening a second window must invalidate the first QR, not run two.
    await cancelHosting();

    final HttpServer server;
    try {
      server = await _bind();
    } on Object catch (e, s) {
      return Err(
        NexoFailure(
          code: FailureCode.networkPermissionDenied,
          message: 'Could not open the pairing listener on port $_port',
          cause: e,
          stackTrace: s,
        ),
      );
    }

    _server = server;
    final token = _vault.issue(validity: validity);

    // The clock is the authority on whether a token is still valid; this timer
    // only releases the socket. They are deliberately different mechanisms, so
    // a test clock cannot leave a real listener open.
    _windowTimer = Timer(validity, () {
      _logger.info(LogCategory.pairing, 'Pairing window expired');
      unawaited(cancelHosting());
    });

    server.listen(
      (request) => unawaited(_handleRequest(request)),
      onError: (Object e, StackTrace s) => _logger.log(
        LogCategory.pairing,
        LogLevel.error,
        'Pairing listener error',
        error: e,
        stackTrace: s,
      ),
      cancelOnError: false,
    );

    _logger.info(
      LogCategory.pairing,
      'Pairing window open',
      context: {'port': server.port},
    );

    return Ok(
      PairingInvitation(
        version: PairingInvitation.currentVersion,
        hostDeviceId: _identity.deviceId,
        hostName: _deviceName,
        hostPlatform: _platform,
        addresses: await _localAddresses(),
        // Not `_port`: with port 0 the OS chose, and the QR must carry the port
        // the listener is actually on.
        port: server.port,
        token: token,
        expiresAt: _clock.now().add(validity),
      ),
    );
  }

  Future<HttpServer> _bind() async {
    final context = SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(_identity.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(_identity.privateKeyPem))
      // The default is 1.2. ADR-002 requires this to be explicit.
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;

    try {
      // Dual-stack, so an IPv6-only network still works.
      return await HttpServer.bindSecure(
        InternetAddress.anyIPv6,
        _port,
        context,
        v6Only: false,
        requestClientCertificate: false,
      );
    } on SocketException {
      // Some networks and sandboxes refuse a dual-stack bind. IPv4 alone is
      // still the overwhelmingly common case.
      return HttpServer.bindSecure(
        InternetAddress.anyIPv4,
        _port,
        context,
        requestClientCertificate: false,
      );
    }
  }

  @override
  Future<void> cancelHosting() async {
    _windowTimer?.cancel();
    _windowTimer = null;
    _vault.clear();

    final server = _server;
    _server = null;
    if (server == null) return;
    // force: true because a joiner may be holding an idle keep-alive socket, and
    // a graceful close would wait for it.
    await server.close(force: true);
  }

  // ---------------------------------------------------------------- host side

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      if (request.method != 'POST' || request.uri.path != claimPath) {
        await _respond(request, HttpStatus.notFound, {'code': 'not_found'});
        return;
      }
      await _handleClaim(request);
    } on Object catch (e, s) {
      _logger.log(
        LogCategory.pairing,
        LogLevel.error,
        'Pairing claim failed',
        error: e,
        stackTrace: s,
      );
      await _respond(request, HttpStatus.internalServerError, {
        'code': FailureCode.unknown,
      });
    }
  }

  Future<void> _handleClaim(HttpRequest request) async {
    final body = await _readBounded(request, maxClaimBytes);
    if (body == null) {
      await _respond(request, HttpStatus.badRequest, {
        'code': FailureCode.pairingPayloadUnsupported,
      });
      return;
    }

    final Map<String, Object?> claim;
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) throw const FormatException();
      claim = decoded;
    } on Object {
      await _respond(request, HttpStatus.badRequest, {
        'code': FailureCode.pairingPayloadUnsupported,
      });
      return;
    }

    final token = claim['tok'];
    final certificatePem = claim['cert'];
    final name = claim['name'];
    final platform = claim['plat'];
    if (token is! String ||
        certificatePem is! String ||
        name is! String ||
        platform is! String) {
      await _respond(request, HttpStatus.badRequest, {
        'code': FailureCode.pairingPayloadUnsupported,
      });
      return;
    }

    final redeemed = _vault.redeem(token);
    if (redeemed case Err(:final failure)) {
      _logger.warn(
        LogCategory.pairing,
        'Pairing claim refused',
        context: {'code': failure.code},
      );
      await _respond(request, HttpStatus.unauthorized, {'code': failure.code});
      return;
    }

    final String joinerDeviceId;
    try {
      joinerDeviceId = DeviceFingerprint.fromCertificatePem(certificatePem);
    } on FormatException {
      await _respond(request, HttpStatus.badRequest, {
        'code': FailureCode.pairingPayloadUnsupported,
      });
      return;
    }

    final peer = PairedDevice(
      deviceId: joinerDeviceId,
      name: name,
      platform: DevicePlatform.fromWire(platform),
      certificatePem: certificatePem,
      pairedAt: _clock.now(),
    );
    final sas = shortAuthString(_identity.deviceId, joinerDeviceId);

    await _respond(request, HttpStatus.ok, {
      'cert': _identity.certificatePem,
      'name': _deviceName,
      'plat': _platform.wire,
      'sas': sas,
    });

    _logger.info(
      LogCategory.pairing,
      'Paired with a new device',
      context: {'deviceId': joinerDeviceId},
    );
    _completions.add(PairingResult(peer: peer, shortAuthString: sas));

    // The token is spent, so the window has done its job. Closing it here is
    // what stops a photographed QR from being useful a second time.
    await cancelHosting();
  }

  Future<void> _respond(
    HttpRequest request,
    int status,
    Map<String, Object?> body,
  ) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      // The listener is about to close on the success path; keeping the socket
      // alive would only delay it.
      ..persistentConnection = false
      ..write(jsonEncode(body));
    await request.response.close();
  }

  /// Reads at most [limit] bytes, returning null if the body is larger or the
  /// connection fails. Never accumulates more than the limit.
  static Future<String?> _readBounded(
    Stream<List<int>> stream,
    int limit,
  ) async {
    final bytes = <int>[];
    try {
      await for (final chunk in stream) {
        bytes.addAll(chunk);
        if (bytes.length > limit) return null;
      }
      return utf8.decode(bytes);
    } on Object {
      return null;
    }
  }

  // -------------------------------------------------------------- joiner side

  @override
  Future<Result<PairingResult>> join(PairingInvitation invitation) async {
    if (invitation.version != PairingInvitation.currentVersion) {
      return Err(
        NexoFailure(
          code: FailureCode.pairingPayloadUnsupported,
          message:
              'Pairing code version ${invitation.version} is not supported',
        ),
      );
    }

    if (invitation.isExpiredAt(_clock.now())) {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingTokenExpired,
          message: 'This pairing code has expired. Show a new one.',
        ),
      );
    }

    final candidates = connectionCandidates(invitation.addresses);
    if (candidates.isEmpty) {
      return const Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'The pairing code carries no address this device can reach',
          isRetryable: true,
        ),
      );
    }

    NexoFailure? lastFailure;
    for (final address in candidates) {
      final attempt = await _claim(address, invitation);
      if (attempt case Ok()) return attempt;

      lastFailure = attempt.failureOrNull;
      // Only a connectivity failure is worth trying the next address for. A
      // refused token or a failed pin is the host's verdict, and it will be the
      // same verdict on every interface it listens on.
      if (lastFailure?.code != FailureCode.peerUnreachable) return attempt;
    }
    return Err(lastFailure!);
  }

  Future<Result<PairingResult>> _claim(
    String address,
    PairingInvitation invitation,
  ) async {
    var pinMismatch = false;

    final context = SecurityContext(withTrustedRoots: false)
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;
    final client = HttpClient(context: context)
      ..connectionTimeout = _connectTimeout
      // With no trusted roots, every certificate reaches this callback — which
      // is exactly what we want, because the OS trust store has no opinion
      // worth having about a self-signed device certificate. Returning false
      // aborts the handshake.
      ..badCertificateCallback = (certificate, host, port) {
        final presented = DeviceFingerprint.fromCertificateDer(certificate.der);
        final matches = presented == invitation.hostDeviceId;
        if (!matches) pinMismatch = true;
        return matches;
      };

    try {
      final request = await client.postUrl(
        Uri(
          scheme: 'https',
          host: address,
          port: invitation.port,
          path: claimPath,
        ),
      );
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'tok': invitation.token,
          'cert': _identity.certificatePem,
          'name': _deviceName,
          'plat': _platform.wire,
        }),
      );

      final response = await request.close().timeout(_connectTimeout);
      final body = await _readBounded(response, maxClaimBytes) ?? '';

      if (response.statusCode != HttpStatus.ok) {
        return Err(_failureFromResponse(response.statusCode, body));
      }
      return _acceptHostResponse(body, invitation);
    } on HandshakeException catch (e, s) {
      if (pinMismatch) {
        return Err(
          NexoFailure(
            code: FailureCode.pairingFingerprintMismatch,
            // Deliberately not the TLS error. A raw handshake message tells the
            // user nothing about the one thing that matters here.
            message: 'This is not the device in the QR code',
            cause: e,
            stackTrace: s,
          ),
        );
      }
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'TLS handshake with $address failed',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    } on Object catch (e, s) {
      // SocketException, HttpException, TimeoutException — from the joiner's
      // point of view these are all "that address did not answer".
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'Could not reach $address:${invitation.port}',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    } finally {
      client.close(force: true);
    }
  }

  Result<PairingResult> _acceptHostResponse(
    String body,
    PairingInvitation invitation,
  ) {
    final Map<String, Object?> json;
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) throw const FormatException();
      json = decoded;
    } on Object {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingPayloadUnsupported,
          message: 'The host sent a response this version cannot read',
        ),
      );
    }

    final certificatePem = json['cert'];
    final name = json['name'];
    final platform = json['plat'];
    if (certificatePem is! String || name is! String || platform is! String) {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingPayloadUnsupported,
          message: 'The host sent an incomplete pairing response',
        ),
      );
    }

    final String hostDeviceId;
    try {
      hostDeviceId = DeviceFingerprint.fromCertificatePem(certificatePem);
    } on FormatException {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingPayloadUnsupported,
          message: 'The host sent a certificate that could not be read',
        ),
      );
    }

    // The pin proved the host holds the private key for the fingerprint in the
    // QR. This proves the certificate it asked us to *trust from now on* is that
    // same certificate — without it a host could authenticate as itself and
    // then install somebody else's identity in our trust bundle.
    if (hostDeviceId != invitation.hostDeviceId) {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingFingerprintMismatch,
          message: 'This is not the device in the QR code',
        ),
      );
    }

    final sas = shortAuthString(_identity.deviceId, hostDeviceId);
    if (json['sas'] is String && json['sas'] != sas) {
      // Both sides derive this from the same two fingerprints, so a disagreement
      // means the peer computed it differently — a bug or a version skew, not an
      // attack the pin has not already stopped. Ours is the one we display.
      _logger.warn(
        LogCategory.pairing,
        'Peer reported a different short auth string',
      );
    }

    return Ok(
      PairingResult(
        peer: PairedDevice(
          deviceId: hostDeviceId,
          // Learned over the authenticated channel. The QR's copy is display-only
          // and is never trusted for this.
          name: name,
          platform: DevicePlatform.fromWire(platform),
          certificatePem: certificatePem,
          pairedAt: _clock.now(),
        ),
        shortAuthString: sas,
      ),
    );
  }

  NexoFailure _failureFromResponse(int statusCode, String body) {
    String? code;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, Object?> && decoded['code'] is String) {
        code = decoded['code']! as String;
      }
    } on Object {
      code = null;
    }

    return switch (code) {
      FailureCode.pairingTokenExpired => const NexoFailure(
        code: FailureCode.pairingTokenExpired,
        message: 'This pairing code has expired. Show a new one.',
      ),
      FailureCode.pairingTokenAlreadyUsed => const NexoFailure(
        code: FailureCode.pairingTokenAlreadyUsed,
        message: 'This pairing code has already been used.',
      ),
      FailureCode.pairingTokenInvalid => const NexoFailure(
        code: FailureCode.pairingTokenInvalid,
        message: 'The host did not recognise this pairing code.',
      ),
      FailureCode.pairingPayloadUnsupported => const NexoFailure(
        code: FailureCode.pairingPayloadUnsupported,
        message: 'The host could not read this pairing request.',
      ),
      _ => NexoFailure(
        code: FailureCode.pairingTokenInvalid,
        message: 'The host refused the pairing request (HTTP $statusCode)',
      ),
    };
  }

  /// Addresses worth putting in a QR code: every non-loopback, non-link-local
  /// address this device currently holds.
  static Future<List<String>> _enumerateLocalAddresses() async {
    final interfaces = await NetworkInterface.list(
      includeLoopback: false,
      includeLinkLocal: false,
    );
    return connectionCandidates(
      interfaces.expand((i) => i.addresses).map((a) => a.address),
    );
  }

  /// Releases the completion stream. After this the channel cannot be reused.
  Future<void> dispose() async {
    await cancelHosting();
    await _completions.close();
  }
}
