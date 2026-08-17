// Diagnostic matrix: find out exactly WHICH part of mutual TLS Dart supports
// when both peers are self-signed and trust is by fingerprint.
//
// Hypothesis: with requestClientCertificate:true the server still runs BoringSSL
// chain verification on the presented client cert. Since the client cert is
// self-signed and the server's SecurityContext trusts nothing, the handshake
// aborts before HTTP. If so, the fix is to add each paired device's certificate
// to the server context as a trust anchor at pairing time.

import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const certDir = 'certs';

Uint8ListLike der(String name) =>
    Process.runSync('openssl', ['x509', '-in', '$certDir/$name', '-outform', 'DER'],
            stdoutEncoding: null)
        .stdout as Uint8ListLike;

typedef Uint8ListLike = List<int>;

String fp(List<int> d) => sha256.convert(d).toString();

Future<void> scenario(
  String label, {
  required bool requestClientCert,
  required bool serverTrustsClient,
  required bool clientSendsCert,
}) async {
  print('\n--- $label ---');
  print('    requestClientCertificate=$requestClientCert  '
      'serverTrustsClientCert=$serverTrustsClient  clientSendsCert=$clientSendsCert');

  final serverCtx = SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(File('$certDir/mac.crt').readAsBytesSync())
    ..usePrivateKeyBytes(File('$certDir/mac.pk8.pem').readAsBytesSync());

  if (serverTrustsClient) {
    // Pin the paired device by installing its self-signed cert as a trust anchor.
    serverCtx.setTrustedCertificatesBytes(
        File('$certDir/android.crt').readAsBytesSync());
    // Tell the client which CA names we accept, so it knows to send its cert.
    serverCtx
        .setClientAuthoritiesBytes(File('$certDir/android.crt').readAsBytesSync());
  }

  HttpServer? server;
  try {
    server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      0,
      serverCtx,
      requestClientCertificate: requestClientCert,
    );
  } catch (e) {
    print('    [server] bind failed: $e');
    return;
  }

  server.listen((req) async {
    final peer = req.certificate;
    print('    [server] request received. peerCert='
        '${peer == null ? "NULL" : "${fp(peer.der).substring(0, 16)}... (${peer.subject.trim()})"}');
    var n = 0;
    await for (final c in req) {
      n += c.length;
    }
    print('    [server] streamed $n bytes');
    req.response.write('ok');
    await req.response.close();
  }, onError: (e) => print('    [server] socket error: $e'));

  final clientCtx = SecurityContext(withTrustedRoots: false);
  if (clientSendsCert) {
    clientCtx
      ..useCertificateChainBytes(File('$certDir/android.crt').readAsBytesSync())
      ..usePrivateKeyBytes(File('$certDir/android.pk8.pem').readAsBytesSync());
  }
  final client = HttpClient(context: clientCtx);
  final expected = fp(der('mac.crt'));
  client.badCertificateCallback = (c, h, p) => fp(c.der) == expected;

  try {
    final r = await client.postUrl(Uri.parse('https://127.0.0.1:${server.port}/x'));
    r.add(utf8.encode('payload' * 50));
    final resp = await r.close();
    final body = await resp.transform(utf8.decoder).join();
    print('    [client] SUCCESS HTTP ${resp.statusCode} "$body"');
  } catch (e) {
    print('    [client] FAILED: $e');
  } finally {
    client.close(force: true);
    await server.close(force: true);
  }
}

Future<void> main() async {
  print('mac fp     = ${fp(der("mac.crt"))}');
  print('android fp = ${fp(der("android.crt"))}');

  await scenario('A. Baseline: server auth only, no client cert',
      requestClientCert: false, serverTrustsClient: false, clientSendsCert: false);

  await scenario('B. Request client cert, server trusts nothing (the failing case)',
      requestClientCert: true, serverTrustsClient: false, clientSendsCert: true);

  await scenario('C. Request client cert, server trusts the paired cert',
      requestClientCert: true, serverTrustsClient: true, clientSendsCert: true);

  await scenario('D. Server trusts paired cert, but client sends NO cert',
      requestClientCert: true, serverTrustsClient: true, clientSendsCert: false);
}
