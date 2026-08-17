# Nexo

> **Connect your devices. Move anything.**

Nexo moves clipboard content, text, links and files between your own devices over your
local network — directly, device to device, without going through a server.

**Platforms:** macOS and Android
**Stack:** Flutter / Dart, with native Swift and Kotlin where the platform requires it

---

## Status

Working, on real hardware. Two devices pair over a QR code, find each other on the LAN,
and transfer text end to end.

| | |
|---|---|
| Device identity | ✅ ECDSA P-256, generated on device, stored in Keychain / Keystore |
| QR pairing | ✅ verified macOS ↔ Android, survives a cold restart |
| LAN discovery | ✅ mDNS, mutual, verified on hardware |
| Text transfer | ✅ HTTP over mutually-pinned TLS 1.3 |
| Clipboard sync | in progress |
| File transfer | not yet |
| Cloud relay | deliberately not built — see below |

**~300 tests**, all socket paths exercised against real sockets rather than mocks.

---

## How it works

### Trust is a pinned certificate, not an account

Every device generates a self-signed ECDSA P-256 certificate on first launch. Its
identity *is* that certificate:

```
deviceId = base32( SHA-256( certificate DER ) )
```

Pairing shows a QR code containing that fingerprint plus a single-use token valid for two
minutes. The scanning device pins the fingerprint during the TLS handshake, so a
man-in-the-middle cannot succeed — it would need the matching private key. The token
proves the scanner physically saw the screen.

There is no PAKE here on purpose. A PAKE exists to bootstrap trust from a weak retyped
PIN; a QR code carries a full 256-bit fingerprint, so there is no weak secret left to
protect.

### Discovery is a hint, never a dependency

Devices advertise `_nexo._tcp` over mDNS carrying only a fingerprint and port — no device
name, because a LAN announcement is visible to every machine on the network.

Discovery is unauthenticated by design: it answers *"where is this fingerprint?"* and
nothing more. Spoofing it achieves nothing, because trust is decided by the TLS handshake.
Everything degrades to a direct address if discovery is blocked by the network or a
permission.

### Local-first, genuinely

Pairing, discovery, transfer and history all work with no internet connection and no
account. There is no cloud in this codebase — not stubbed, not disabled, absent. Adding a
signup wall before a utility that sends text to your own laptop would be a poor trade,
and building the remote path first tends to make the local path quietly depend on it.

---

## Architecture

A Dart pub workspace. The domain layer has zero dependencies and no knowledge of Flutter,
sockets or SQL.

```
packages/
  nexo_core        Result/failure types, redacting logger, clock, monotonic ULID
  nexo_domain      Entities, enums, transfer state machine (pure functions)
  nexo_security    Device identity, fingerprints, TLS trust bundle
  nexo_network     Pairing channel, mDNS discovery, TLS transport
  nexo_platform    Native bindings (mDNS, clipboard)
  nexo_data        Drift database, DAOs, repositories
  nexo_data_flutter  Flutter database binding (background isolate)
  nexo_sync        Retry policy, persistent offline queue
apps/
  nexo_app         UI, dependency injection, application services
spikes/            Runnable experiments that settled design decisions
```

`nexo_network` and `nexo_data` never depend on each other. They meet only in the
application layer, which is where rules that span both are enforced — for example, that a
pairing is not complete until the peer is durably stored.

---

## Two findings worth knowing if you build something similar

**Dart cannot enforce client certificates in a TLS handshake.** `HttpServer.bindSecure`
has no `requireClientCertificate`, and `HttpServer.listenOn` won't accept a
`SecureServerSocket`. A client that sends **no certificate at all** still reaches your
request handler with `certificate == null`. Miss that check and your server is
unauthenticated while passing every manual test. Nexo funnels every request through one
gate, with a regression test that connects anonymously and asserts rejection.

**Android cannot read the clipboard in the background.** Since Android 10, reads require
window focus or being the default IME — a foreground service has neither, and an
AccessibilityService is both ineffective here and a Play policy violation. So clipboard
sync is asymmetric and the product says so: Mac → Android is automatic, Android → Mac is
one tap via the share sheet or a quick settings tile.

---

## Running it

```bash
flutter pub get
flutter test                     # unit tests
flutter run -d macos             # or -d <android-device-id>
```

### macOS needs a signing identity

Nexo stores a private key in the Keychain, which requires the `keychain-access-groups`
entitlement, which Xcode grants only to a signed build. A free Apple ID is enough:

```bash
open apps/nexo_app/macos/Runner.xcworkspace
# Runner target → Signing & Capabilities → Team → your Apple ID
```

Then verify against the real Keychain:

```bash
cd apps/nexo_app && flutter test integration_test/ -d macos
```

### Android needs a physical device

Emulators do not support NSD/mDNS at all, so discovery cannot work there. Pairing may
still work, since it is a one-way connection from the phone to the Mac.

```bash
./scripts/check_dev_setup.sh   # reports whether this machine can run Nexo
```

---

## A note on the code comments

Source comments cite `PRD §…` and `ADR-…`. Those are the product requirements document
and architecture decision records, which are kept in a private repository — the rules
they refer to are stated inline wherever they matter, so nothing here depends on reading
them. `PRD §27 forbids unbounded retry loops`, for instance, means exactly what it says.

## License

Not yet chosen.
