// Spike: can pure Dart do mutually-authenticated TLS between two self-signed
// peers, where trust is established ONLY by pinning SHA-256(certificate DER)?
//
// This is the load-bearing assumption behind Nexo's LAN transport. If this does
// not work, the transport architecture has to change before any code is written.
//
// Proves:
//   1. HTTPS server with a self-signed cert + requestClientCertificate
//   2. Client pins the server's fingerprint via badCertificateCallback
//   3. Server reads HttpRequest.certificate and pins the client's fingerprint
//   4. Request body streams (never fully buffered)
//   5. An UNPAIRED client is rejected by the server
//   6. A client is protected against a server presenting the WRONG certificate

import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const certDir = 'certs';

String fingerprint(X509Certificate cert) => sha256.convert(cert.der).toString();

String fileFingerprint(String path) =>
    sha256.convert(File(path).readAsBytesSync()).toString();

/// Loads a PEM cert+key as a device identity usable for both server and client.
SecurityContext identity(String certPath, String keyPath) {
  return SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(File(certPath).readAsBytesSync())
    ..usePrivateKeyBytes(File(keyPath).readAsBytesSync());
}

Future<void> main() async {
  // openssl gave us PEM certs; Dart's fingerprint must be over DER. Derive the
  // expected DER fingerprints the same way a real device would at pairing time.
  // stdoutEncoding: null keeps the DER bytes binary instead of UTF-8 decoding them.
  final macDer = Process.runSync(
      'openssl', ['x509', '-in', '$certDir/mac.crt', '-outform', 'DER'],
      stdoutEncoding: null);
  final androidDer = Process.runSync(
      'openssl', ['x509', '-in', '$certDir/android.crt', '-outform', 'DER'],
      stdoutEncoding: null);
  final macFp = sha256.convert(macDer.stdout as List<int>).toString();
  final androidFp = sha256.convert(androidDer.stdout as List<int>).toString();

  print('Mac (server)     fingerprint: $macFp');
  print('Android (client) fingerprint: $androidFp');
  print('');

  // ---- The "Mac" side: an HTTPS server that only talks to paired devices ----
  final pairedDevices = <String>{androidFp}; // established during QR pairing

  final server = await HttpServer.bindSecure(
    InternetAddress.loopbackIPv4,
    0,
    identity('$certDir/mac.crt', '$certDir/mac.pk8.pem'),
    requestClientCertificate: true, // NOT `require` — we verify manually
  );
  print('Server listening on port ${server.port}');

  server.listen((HttpRequest request) async {
    final peer = request.certificate;
    if (peer == null) {
      print('  [server] REJECT: client presented no certificate');
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final fp = fingerprint(peer);
    if (!pairedDevices.contains(fp)) {
      print('  [server] REJECT: unpaired device ${fp.substring(0, 16)}...');
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    // Stream the body rather than buffering it, proving large payloads are safe.
    var bytes = 0;
    await for (final chunk in request) {
      bytes += chunk.length;
    }
    print('  [server] ACCEPT paired device ${fp.substring(0, 16)}... '
        '(streamed $bytes bytes, subject="${peer.subject.trim()}")');
    request.response.write('ok');
    await request.response.close();
  });

  // ---------- Test 1: paired Android connects to the Mac (happy path) --------
  print('\nTEST 1: paired device, correct server fingerprint -> expect ACCEPT');
  await attempt(
    port: server.port,
    clientCert: '$certDir/android.crt',
    clientKey: '$certDir/android.pk8.pem',
    expectedServerFp: macFp,
  );

  // ---------- Test 2: client pins the WRONG server fingerprint --------------
  print('\nTEST 2: correct client, WRONG expected server fingerprint '
      '-> expect client to refuse');
  await attempt(
    port: server.port,
    clientCert: '$certDir/android.crt',
    clientKey: '$certDir/android.pk8.pem',
    expectedServerFp: 'deadbeef' * 8, // an impostor server
  );

  // ---------- Test 3: an unpaired third device tries to connect -------------
  print('\nTEST 3: UNPAIRED device with a valid self-signed cert '
      '-> expect server REJECT');
  await attempt(
    port: server.port,
    clientCert: '$certDir/rogue.crt',
    clientKey: '$certDir/rogue.pk8.pem',
    expectedServerFp: macFp,
  );

  await server.close(force: true);
  print('\nSpike complete.');
}

Future<void> attempt({
  required int port,
  required String clientCert,
  required String clientKey,
  required String expectedServerFp,
}) async {
  final client = HttpClient(context: identity(clientCert, clientKey));

  // This is the pinning decision: the OS trust store is irrelevant, the only
  // question is whether this is the exact certificate we paired with.
  client.badCertificateCallback = (X509Certificate cert, String host, int p) {
    final actual = fingerprint(cert);
    final ok = actual == expectedServerFp;
    print('  [client] server presented ${actual.substring(0, 16)}... '
        '-> ${ok ? "PINNED MATCH, proceeding" : "MISMATCH, refusing"}');
    return ok;
  };

  try {
    final req = await client.postUrl(Uri.parse('https://127.0.0.1:$port/nexo'));
    req.add(utf8.encode('Hello from Nexo' * 100));
    final resp = await req.close();
    final body = await resp.transform(utf8.decoder).join();
    print('  [client] RESULT: HTTP ${resp.statusCode} "$body"');
  } catch (e) {
    print('  [client] RESULT: connection failed -> ${e.runtimeType}');
  } finally {
    client.close(force: true);
  }
}
