import 'dart:io';

/// Whether [address] is link-local and therefore unusable for a Nexo connection.
///
/// IPv6 link-local addresses need a scope id (`%en0`) to be routable, and Dart
/// drops it — `InternetAddress` does not carry one and `Uri` rejects the textual
/// form outright. mDNS hands these back routinely, sometimes as the *first*
/// address, so filtering them is not an optimisation: connecting to one produces
/// a confusing socket error rather than a useful failure.
///
/// The range is `fe80::/10`, which covers `fe80` through `febf` — not merely
/// addresses that begin with the four characters `fe80`.
bool isLinkLocal(String address) {
  final bare = address.split('%').first.toLowerCase();

  if (bare.startsWith('169.254.')) return true;

  // fe80::/10: first 10 bits fixed, so the second byte's top two bits are the
  // only variable part of the prefix.
  final groups = bare.split(':');
  if (groups.length < 2) return false;
  final first = int.tryParse(groups.first, radix: 16);
  if (first == null) return false;
  return first >= 0xfe80 && first <= 0xfebf;
}

/// Orders and filters advertised addresses into ones worth dialling.
///
/// IPv4 first: it is what every home network actually routes, and a peer that
/// answers on both should not pay an IPv6 timeout first. Everything link-local
/// or unparseable is dropped, so an empty result means "this peer is
/// unreachable" — a statement the caller can turn into an actionable failure —
/// rather than a socket error thrown from somewhere deeper.
List<String> connectionCandidates(Iterable<String> addresses) {
  final ipv4 = <String>[];
  final ipv6 = <String>[];
  final seen = <String>{};

  for (final address in addresses) {
    if (!seen.add(address)) continue;
    if (isLinkLocal(address)) continue;

    final parsed = InternetAddress.tryParse(address.split('%').first);
    if (parsed == null) continue;

    (parsed.type == InternetAddressType.IPv4 ? ipv4 : ipv6).add(address);
  }

  return [...ipv4, ...ipv6];
}
