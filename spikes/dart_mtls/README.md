# Spike: Dart mutual TLS + certificate fingerprint pinning

Runnable evidence for the LAN transport design. Findings are written up in
[`docs/research/spikes/2026-08-17-dart-mtls-fingerprint-pinning.md`](../../docs/research/spikes/2026-08-17-dart-mtls-fingerprint-pinning.md).

**Re-run this before changing anything about how devices authenticate each other.**

```bash
./gen_certs.sh          # four throwaway self-signed identities
dart pub get
dart run bin/spike.dart # happy path + impostor server + unpaired client
dart run bin/diag.dart  # matrix: which mTLS configurations Dart actually supports
dart run bin/diag2.dart # multi-device trust bundle + the anonymous-client trap
```

## What each one demonstrates

| File | Demonstrates |
|---|---|
| `bin/spike.dart` | End-to-end pinning in both directions; shows the naive config fails |
| `bin/diag.dart` | Why it fails: the server verifies the client chain (finding F2) |
| `bin/diag2.dart` | Multiple paired devices; anonymous client reaches the handler (F6) |

## The one thing to remember

`requestClientCertificate: true` does **not** require a certificate. A client that
sends none still reaches your request handler with `HttpRequest.certificate == null`,
and `requireClientCertificate` is unavailable when serving HTTP. Rejecting the null
case is the only thing standing between Nexo and an unauthenticated open port.
