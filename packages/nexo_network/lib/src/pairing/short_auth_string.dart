import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:nexo_security/nexo_security.dart';

/// Domain separation: without it this digest could collide with some other
/// SHA-256 over the same two fingerprints computed elsewhere in the system.
const _sasDomain = 'nexo-sas-v1';

/// Length in characters. Six base32 characters is 30 bits — far too little for
/// an authentication decision, and ample for a human eyeball check that the two
/// screens agree.
const _sasLength = 6;

/// A short verification string binding both device identities.
///
/// Displayed on both devices after pairing so a user *may* confirm they match.
/// It is defence in depth against a compromised QR display, not a required step
/// — the pinned fingerprint already makes a man-in-the-middle impossible.
///
/// The fingerprints are sorted before hashing so both devices compute the same
/// value without having to agree on who is host and who is joiner.
///
/// **Never use this to authenticate anything in code.** Six characters is not
/// collision-resistant; it exists for a person to read.
String shortAuthString(String fingerprintA, String fingerprintB) {
  final (low, high) = fingerprintA.compareTo(fingerprintB) <= 0
      ? (fingerprintA, fingerprintB)
      : (fingerprintB, fingerprintA);

  final digest = sha256.convert(utf8.encode('$_sasDomain$low$high'));
  return DeviceFingerprint.encodeBase32(digest.bytes).substring(0, _sasLength);
}
