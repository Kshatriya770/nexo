// Spike: can pure Dart mint an X.509 certificate that Dart's own TLS stack
// (BoringSSL) actually accepts, for BOTH server and client roles?
//
// This is the highest-risk unknown in Nexo's transport design. ADR-002 assumes
// each device generates a self-signed ECDSA P-256 certificate at first launch.
// Dart has no X.509 generation API, so this must come from basic_utils +
// pointycastle. If BoringSSL rejects the result, ADR-002 has to change.
//
// Success criteria:
//   1. Generate an EC P-256 keypair and a self-signed cert with CA:TRUE.
//   2. SecurityContext accepts the cert + key (server role).
//   3. SecurityContext accepts it as a trust anchor (peer role).
//   4. A real mutually-authenticated TLS handshake completes.
//   5. Fingerprints computed over the DER match on both sides.

import 'dart:convert';
import 'dart:io';

import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;

class DeviceIdentity {
  DeviceIdentity(this.name, this.certPem, this.privateKeyPem);
  final String name;
  final String certPem;
  final String privateKeyPem;

  /// What Nexo would use as the device id.
  String get fingerprint {
    final der = _pemToDer(certPem);
    return sha256.convert(der).toString();
  }
}

List<int> _pemToDer(String pem) {
  final body = pem
      .replaceAll('-----BEGIN CERTIFICATE-----', '')
      .replaceAll('-----END CERTIFICATE-----', '')
      .replaceAll(RegExp(r'\s'), '');
  return base64.decode(body);
}

/// Mints a device identity exactly as nexo_security would at first launch.
DeviceIdentity mintIdentity(String commonName) {
  final pair = CryptoUtils.generateEcKeyPair(curve: 'prime256v1');
  final priv = pair.privateKey as pc.ECPrivateKey;
  final pub = pair.publicKey as pc.ECPublicKey;

  final csr = X509Utils.generateEccCsrPem({'CN': commonName}, priv, pub);

  final certPem = X509Utils.generateSelfSignedCertificate(
    priv,
    csr,
    3650,
    // Spike finding F4: without CA:TRUE the cert cannot serve as a trust
    // anchor, and the failure looks like an unrelated handshake error.
    cA: true,
    // Default is '1' for every certificate; give each device a distinct serial.
    serialNumber: DateTime.now().microsecondsSinceEpoch.toString(),
  );

  return DeviceIdentity(
    commonName,
    certPem,
    CryptoUtils.encodeEcPrivateKeyToPem(priv),
  );
}

Future<void> main() async {
  print('=== 1. Minting two device identities in pure Dart ===');
  final mac = mintIdentity('nexo-mac');
  final android = mintIdentity('nexo-android');
  print('  mac     : ${mac.fingerprint.substring(0, 24)}...');
  print('  android : ${android.fingerprint.substring(0, 24)}...');
  print('  key PEM starts: ${mac.privateKeyPem.split("\n").first}');

  print('\n=== 2. Does OpenSSL consider these well-formed? ===');
  final tmp = Directory.systemTemp.createTempSync('nexo_certgen');
  final macCert = File('${tmp.path}/mac.crt')..writeAsStringSync(mac.certPem);
  final check = Process.runSync(
      'openssl', ['x509', '-in', macCert.path, '-noout', '-text']);
  if (check.exitCode != 0) {
    print('  OpenSSL REJECTED the certificate:\n${check.stderr}');
  } else {
    final text = check.stdout as String;
    for (final needle in [
      'Signature Algorithm: ecdsa-with-SHA256',
      'Public Key Algorithm: id-ecPublicKey',
      'CA:TRUE',
    ]) {
      print('  ${text.contains(needle) ? "OK  " : "MISS"} $needle');
    }
  }

  print('\n=== 3. Does Dart SecurityContext accept cert + key? ===');
  SecurityContext serverCtx;
  try {
    serverCtx = SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(mac.certPem))
      ..usePrivateKeyBytes(utf8.encode(mac.privateKeyPem));
    print('  ACCEPTED');
  } catch (e) {
    print('  REJECTED -> $e');
    print('\nADR-002 CANNOT STAND AS WRITTEN.');
    return;
  }

  print('\n=== 4. Real mutually-authenticated TLS handshake ===');
  serverCtx
    ..setTrustedCertificatesBytes(utf8.encode(android.certPem))
    ..setClientAuthoritiesBytes(utf8.encode(android.certPem));

  final server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4, 0, serverCtx,
      requestClientCertificate: true);

  server.listen((req) async {
    final peer = req.certificate;
    final fp = peer == null ? null : sha256.convert(peer.der).toString();
    print('  [server] peer cert: '
        '${fp == null ? "NONE" : "${fp.substring(0, 24)}..."}');
    print('  [server] matches Android identity: ${fp == android.fingerprint}');
    await req.drain<void>();
    req.response.write('ok');
    await req.response.close();
  });

  final clientCtx = SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(utf8.encode(android.certPem))
    ..usePrivateKeyBytes(utf8.encode(android.privateKeyPem));

  final client = HttpClient(context: clientCtx)
    ..badCertificateCallback = (cert, host, port) {
      final fp = sha256.convert(cert.der).toString();
      final ok = fp == mac.fingerprint;
      print('  [client] server cert ${fp.substring(0, 24)}... '
          '-> ${ok ? "PINNED MATCH" : "MISMATCH"}');
      return ok;
    };

  try {
    final req = await client.getUrl(
        Uri.parse('https://127.0.0.1:${server.port}/nexo/v1/info'));
    final resp = await req.close();
    final body = await resp.transform(utf8.decoder).join();
    print('  [client] HTTP ${resp.statusCode} "$body"');
    print('\nRESULT: pure-Dart certificate generation WORKS end to end.');
  } catch (e) {
    print('  [client] FAILED: $e');
    print('\nRESULT: handshake failed with Dart-generated certs.');
  } finally {
    client.close(force: true);
    await server.close(force: true);
    tmp.deleteSync(recursive: true);
  }
}
