/// A service seen on the network, as the platform reports it.
final class MdnsService {
  const MdnsService({
    required this.name,
    required this.serviceType,
    required this.addresses,
    required this.port,
    required this.txt,
  });

  /// The instance name. Advisory only — see [instanceNameFor].
  final String name;

  /// As reported, which is not necessarily as advertised. Normalise before
  /// comparing.
  final String serviceType;

  final List<String> addresses;
  final int port;

  /// TXT record. Android delivers **no TXT data at browse time** — it arrives on
  /// resolution — so a backend must not emit until it has resolved.
  final Map<String, String> txt;

  @override
  String toString() => 'MdnsService($name, $serviceType, $addresses:$port)';
}

/// The platform mDNS binding.
///
/// Deliberately tiny, and deliberately the only thing in the discovery path that
/// needs Flutter. Everything that is actually easy to get wrong — deduplication,
/// expiry, link-local filtering, service-type normalisation, the re-advertise
/// watchdog — lives above this interface in plain Dart, where it is testable
/// without a device.
///
/// The production implementation wraps `bonsoir` (ADR-003) and lives in
/// `nexo_platform`.
abstract interface class MdnsBackend {
  /// Announces this device. Implementations must read the final instance name
  /// back from the registration callback, because mDNS renames on conflict.
  Future<void> register({
    required String serviceType,
    required String name,
    required int port,
    required Map<String, String> txt,
  });

  /// Must be called for every [register]. Android counts registrations and
  /// resolutions toward a limit of ten concurrent requests, and a leaked one
  /// surfaces as `FAILURE_MAX_LIMIT` on an unrelated operation later.
  Future<void> unregister();

  Future<void> startBrowse(String serviceType);

  Future<void> stopBrowse();

  /// Fully resolved services, with addresses and TXT populated.
  Stream<MdnsService> get resolved;
}
