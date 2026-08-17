import 'package:nexo_security/nexo_security.dart';

/// Nexo's DNS-SD service type, written exactly the way both platforms accept.
///
/// **Do not add a trailing dot and do not append `.local`.** Android's
/// `NsdManager` validates the type against a regex that accepts `_nexo._tcp`
/// and `_nexo._tcp.` but rejects `_nexo._tcp.local` outright — the framework
/// appends the domain itself. Apple's `NWBrowser` takes the bare type with
/// `local.` as a separate argument.
const nexoServiceType = '_nexo._tcp';

/// Discovery protocol version, advertised in TXT so a future version can be
/// ignored rather than misread.
const nexoDiscoveryVersion = '1';

/// TXT keys. Two characters because DNS-SD recommends short keys and caps
/// `key + value` at 255 bytes.
const txtDeviceIdKey = 'id';
const txtVersionKey = 'v';

/// Canonicalises a service type reported by the platform.
///
/// The value handed back by discovery is **not** the string that was passed in:
/// the stacks add and strip trailing dots and domain suffixes as they see fit.
/// Comparing raw strings produces a discovery layer that works on one platform
/// and silently finds nothing on the other.
String normalizeServiceType(String serviceType) {
  var value = serviceType.toLowerCase().trim();
  while (value.endsWith('.')) {
    value = value.substring(0, value.length - 1);
  }
  if (value.endsWith('.local')) {
    value = value.substring(0, value.length - '.local'.length);
  }
  while (value.endsWith('.')) {
    value = value.substring(0, value.length - 1);
  }
  return value;
}

/// The mDNS instance name for a device.
///
/// **Advisory only.** mDNS resolves conflicts by renaming — Android appends
/// ` (2)`, then ` (3)` — and it can do so *after* registration reports success.
/// Never key protocol behaviour on this string; identity lives in the TXT
/// record and, definitively, in the TLS certificate.
String instanceNameFor(String deviceId) =>
    'nexo-${DeviceFingerprint.shortForm(deviceId)}';
