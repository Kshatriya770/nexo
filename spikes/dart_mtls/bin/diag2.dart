// Follow-up: (E) does requireClientCertificate close the "no cert" hole at the
// handshake layer, and (F) can the server trust MULTIPLE paired devices at once
// while still rejecting an unpaired one?

import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const certDir = 'certs';

List<int> der(String n) => Process.runSync(
        'openssl', ['x509', '-in', '$certDir/$n', '-outform', 'DER'],
        stdoutEncoding: null)
    .stdout as List<int>;

String fp(List<int> d) => sha256.convert(d).toString();

Future<void> main() async {
  final macFp = fp(der('mac.crt'));
  final androidFp = fp(der('android.crt'));
  final rogueFp = fp(der('rogue.crt'));

  // The server's trust store = every device the user has paired, concatenated.
  final trustBundle = <int>[
    ...File('$certDir/android.crt').readAsBytesSync(),
    ...File('$certDir/mac2.crt').readAsBytesSync(),
  ];
  final paired = {androidFp: 'Android', fp(der('mac2.crt')): 'Second Mac'};

  final ctx = SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(File('$certDir/mac.crt').readAsBytesSync())
    ..usePrivateKeyBytes(File('$certDir/mac.pk8.pem').readAsBytesSync())
    ..setTrustedCertificatesBytes(trustBundle)
    ..setClientAuthoritiesBytes(trustBundle);

  // FINDING: HttpServer.listenOn(ServerSocket) cannot accept a SecureServerSocket,
  // so requireClientCertificate is unreachable when serving HTTP. bindSecure +
  // an application-level null check is the only available shape.
  final server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4, 0, ctx,
      requestClientCertificate: true);

  server.listen((req) async {
    final peer = req.certificate;
    final f = peer == null ? null : fp(peer.der);
    final who = f == null ? null : paired[f];
    print('    [server] peer=${who ?? "UNKNOWN"} '
        '${f == null ? "(no cert)" : "${f.substring(0, 12)}..."}');
    await req.drain();
    req.response.write(who ?? 'denied');
    await req.response.close();
  }, onError: (e) => print('    [server] error: $e'));

  Future<void> tryConnect(String label, String? cert, String? key) async {
    final cc = SecurityContext(withTrustedRoots: false);
    if (cert != null) {
      cc
        ..useCertificateChainBytes(File('$certDir/$cert').readAsBytesSync())
        ..usePrivateKeyBytes(File('$certDir/$key').readAsBytesSync());
    }
    final c = HttpClient(context: cc)
      ..badCertificateCallback = (x, h, p) => fp(x.der) == macFp;
    try {
      final r = await c.getUrl(Uri.parse('https://127.0.0.1:${server.port}/'));
      final resp = await r.close();
      print('    $label -> HTTP ${resp.statusCode} '
          '"${await resp.transform(utf8.decoder).join()}"');
    } catch (e) {
      print('    $label -> BLOCKED (${e.runtimeType})');
    } finally {
      c.close(force: true);
    }
  }

  print('\nE/F. requireClientCertificate + multi-device trust bundle');
  await tryConnect('paired Android      ', 'android.crt', 'android.pk8.pem');
  await tryConnect('paired second Mac   ', 'mac2.crt', 'mac2.pk8.pem');
  await tryConnect('UNPAIRED rogue      ', 'rogue.crt', 'rogue.pk8.pem');
  await tryConnect('anonymous (no cert) ', null, null);

  print('\n(rogue fingerprint was ${rogueFp.substring(0, 12)}...)');
  await server.close(force: true);
}
