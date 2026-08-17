import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_data_flutter/nexo_data_flutter.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:nexo_platform/nexo_platform.dart';
import 'package:nexo_security/nexo_security.dart';
import 'package:nexo_sync/nexo_sync.dart';
import 'package:path_provider/path_provider.dart';

import '../application/pairing_service.dart';
import '../application/repository_peer_trust_provider.dart';
import '../application/transfer_service.dart';
import '../platform/console_logger.dart';
import '../platform/flutter_secure_key_value_store.dart';
import '../platform/local_device_info.dart';

/// ⚠️ Riverpod 3 disposes providers once nothing is watching them, and pauses
/// subscriptions whose consumers leave the widget tree.
///
/// For UI state that is correct. For Nexo's long-lived machinery — device
/// identity, and later discovery and the transfer engine — it is a correctness
/// bug: a transfer that pauses because the user navigated to Settings is a
/// broken transfer.
///
/// Every provider below that owns a service calls `ref.keepAlive()`. See
/// ADR-003.

final loggerProvider = Provider<NexoLogger>((ref) {
  ref.keepAlive();
  return const ConsoleLogger();
});

final clockProvider = Provider<Clock>((ref) {
  ref.keepAlive();
  return const SystemClock();
});

final secureStoreProvider = Provider<SecureKeyValueStore>((ref) {
  ref.keepAlive();
  return FlutterSecureKeyValueStore(logger: ref.watch(loggerProvider));
});

final localDeviceInfoProvider = FutureProvider<LocalDeviceInfo>((ref) {
  ref.keepAlive();
  return LocalDeviceInfo.load();
});

final deviceIdentityServiceProvider = FutureProvider<DeviceIdentityService>((
  ref,
) async {
  ref.keepAlive();
  final info = await ref.watch(localDeviceInfoProvider.future);
  return StoredDeviceIdentityService(
    store: ref.watch(secureStoreProvider),
    commonName: info.certificateCommonName,
    logger: ref.watch(loggerProvider),
  );
});

/// This device's identity, generated on first launch and persisted thereafter.
///
/// Exposed as a `Result` rather than by throwing: identity failure is an
/// expected state with a real recovery path (the keychain may be unavailable),
/// and the UI must be able to say so rather than showing a crash.
final deviceIdentityProvider = FutureProvider<Result<DeviceIdentity>>((
  ref,
) async {
  ref.keepAlive();
  final service = await ref.watch(deviceIdentityServiceProvider.future);
  return service.getOrCreate();
});

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------

/// Opens the database through `nexo_data_flutter`, which puts SQLite on a
/// **background isolate** by default. Opening it directly on the main isolate
/// would let a long history query or a clipboard sweep block the frame the
/// user is looking at.
final databaseProvider = Provider<NexoDatabase>((ref) {
  ref.keepAlive();
  final db = openNexoDatabase();
  ref.onDispose(db.close);
  return db;
});

final pairedDeviceRepositoryProvider = Provider<PairedDeviceRepository>((ref) {
  ref.keepAlive();
  return DriftPairedDeviceRepository(ref.watch(databaseProvider));
});

final transferRepositoryProvider = Provider<TransferRepository>((ref) {
  ref.keepAlive();
  return DriftTransferRepository(ref.watch(databaseProvider));
});

/// Paired devices, live.
///
/// Note this emits only on *trust-relevant* change — a `lastSeenAt` heartbeat
/// deliberately does not fire it, because the same stream rebuilds the TLS
/// listener. If the Devices screen ever needs live "last seen", that is a
/// second watch method, not a loosening of this one.
final pairedDevicesProvider = StreamProvider<List<PairedDevice>>((ref) {
  ref.keepAlive();
  return ref.watch(pairedDeviceRepositoryProvider).watchActive();
});

/// The transport's trust source. Rebuilding the TLS listener is driven from
/// here (ADR-002 / spike F3).
final peerTrustProvider = Provider<PeerTrustProvider>((ref) {
  ref.keepAlive();
  return RepositoryPeerTrustProvider(ref.watch(pairedDeviceRepositoryProvider));
});

/// The persistent offline queue.
///
/// [startupRecoveryProvider] must run for this to drain correctly after a
/// crash — see the note there.
final syncQueueProvider = Provider<DriftSyncQueue>((ref) {
  ref.keepAlive();
  return DriftSyncQueue(
    ref.watch(databaseProvider),
    logger: ref.watch(loggerProvider),
  );
});

/// One-time recovery at launch.
///
/// Items that were in flight when the app was killed stay claimed forever
/// otherwise, and the queue quietly stops draining — a failure that looks like
/// "transfers just stopped working" and has no visible cause.
final startupRecoveryProvider = FutureProvider<void>((ref) async {
  ref.keepAlive();
  final recovered = await ref.watch(syncQueueProvider).recoverAbandonedItems();
  recovered.fold(
    (count) => ref
        .watch(loggerProvider)
        .info(
          LogCategory.sync,
          'Requeued abandoned sync items after restart',
          context: {'count': count},
        ),
    (failure) => ref.watch(loggerProvider).failure(LogCategory.sync, failure),
  );
});

// ---------------------------------------------------------------------------
// Discovery
// ---------------------------------------------------------------------------

/// LAN discovery.
///
/// keepAlive matters more here than anywhere else: Riverpod 3 pauses stream
/// subscriptions whose consumers leave the widget tree, and a discovery service
/// that stops advertising when the user navigates away would make this device
/// silently vanish from its peers (ADR-003).
final deviceDiscoveryProvider = Provider<MdnsDeviceDiscovery>((ref) {
  ref.keepAlive();
  final discovery = MdnsDeviceDiscovery(
    backend: BonsoirMdnsBackend(logger: ref.watch(loggerProvider)),
    clock: ref.watch(clockProvider),
    logger: ref.watch(loggerProvider),
  );
  ref.onDispose(discovery.dispose);
  return discovery;
});

/// Starts advertising this device and browsing for peers.
///
/// Discovery is an optimisation, never a dependency (ADR-007) — if this fails,
/// pairing and direct addresses still work, so the failure is logged and
/// surfaced as a status rather than thrown.
final discoveryRunnerProvider = FutureProvider<void>((ref) async {
  ref.keepAlive();

  final identity = (await ref.watch(deviceIdentityProvider.future)).valueOrNull;
  if (identity == null) return;

  final discovery = ref.watch(deviceDiscoveryProvider);
  final logger = ref.watch(loggerProvider);

  // The announcement carries only the fingerprint and port. No device name:
  // a LAN announcement is visible to every machine on the network, including
  // ones the user has never paired with.
  final advertised = await discovery.startAdvertising(
    DeviceAdvertisement(deviceId: identity.deviceId, port: 53318),
  );
  // Logged on success too, not just failure: silence is ambiguous on a real
  // device, where "discovery never started" and "discovery started and found
  // nothing" look identical from outside.
  advertised.fold(
    (_) => logger.info(
      LogCategory.discovery,
      'Advertising on the local network',
      context: {'port': 53318},
    ),
    (failure) => logger.failure(LogCategory.discovery, failure),
  );

  final browsing = await discovery.startBrowsing();
  browsing.fold(
    (_) => logger.info(LogCategory.discovery, 'Browsing for peers'),
    (failure) => logger.failure(LogCategory.discovery, failure),
  );
});

/// Peers currently visible on the network, keyed by device id.
///
/// Discovery is unauthenticated, so this says only "something at this address
/// claims to be that fingerprint". Trust is established by the TLS handshake.
final discoveredPeersProvider = StreamProvider<Map<String, DiscoveredDevice>>((
  ref,
) async* {
  ref.keepAlive();
  ref.watch(discoveryRunnerProvider);

  final logger = ref.watch(loggerProvider);
  final seen = <String, DiscoveredDevice>{};

  // Our own advertisement comes back to us over multicast. Filtering it here
  // rather than inside the discovery service keeps that service free of any
  // notion of "self" — it reports what is on the network, and the app decides
  // what is interesting.
  final selfId = (await ref.watch(deviceIdentityProvider.future))
      .valueOrNull
      ?.deviceId;

  yield* ref
      .watch(deviceDiscoveryProvider)
      .discovered
      .where((device) => device.deviceId != selfId)
      .map((device) {
        final isNew = !seen.containsKey(device.deviceId);
        seen[device.deviceId] = device;
        if (isNew) {
          logger.info(
            LogCategory.discovery,
            'Peer appeared on the network',
            // Addresses are logged because diagnosing discovery without them is
            // guesswork; they are LAN-local and not sensitive.
            context: {
              'deviceId': device.deviceId,
              'addresses': device.addresses.join(','),
              'port': device.port,
            },
          );
        }
        return Map<String, DiscoveredDevice>.unmodifiable(seen);
      });
});

// ---------------------------------------------------------------------------
// Transfer
// ---------------------------------------------------------------------------

final ulidProvider = Provider<UlidGenerator>((ref) {
  ref.keepAlive();
  return UlidGenerator();
});

/// Where inbound bytes are staged before they are verified.
///
/// Application support rather than temp: a partially received transfer is
/// resumable state, and the OS may clear temp between launches.
final stagingStoreProvider = FutureProvider<StagingStore>((ref) async {
  ref.keepAlive();
  final dir = Directory(
    '${(await getApplicationSupportDirectory()).path}/staging',
  );
  if (!dir.existsSync()) dir.createSync(recursive: true);
  return StagingStore(dir);
});

final transferTransportProvider = FutureProvider<TransferTransport>((
  ref,
) async {
  ref.keepAlive();

  final identity = (await ref.watch(deviceIdentityProvider.future)).valueOrNull;
  if (identity == null) throw StateError('Transport needs a device identity');
  final info = await ref.watch(localDeviceInfoProvider.future);

  final transport = LanTransferTransport(
    identity: identity,
    deviceName: info.name,
    platform: info.platform,
    trust: ref.watch(peerTrustProvider),
    staging: await ref.watch(stagingStoreProvider.future),
    clock: ref.watch(clockProvider),
    // Discovery doubles as the address resolver: it already knows where each
    // fingerprint was last seen, and PairedDevice deliberately stores no address.
    resolver: ref.watch(deviceDiscoveryProvider),
    logger: ref.watch(loggerProvider),
  );
  ref.onDispose(transport.stop);
  return transport;
});

final transferServiceProvider = FutureProvider<TransferService>((ref) async {
  ref.keepAlive();

  final identity = (await ref.watch(deviceIdentityProvider.future)).valueOrNull;
  if (identity == null) throw StateError('Transfers need a device identity');

  final service = TransferService(
    transport: await ref.watch(transferTransportProvider.future),
    transfers: ref.watch(transferRepositoryProvider),
    selfDeviceId: identity.deviceId,
    clock: ref.watch(clockProvider),
    ulid: ref.watch(ulidProvider),
    logger: ref.watch(loggerProvider),
  );
  ref.onDispose(service.stop);
  return service;
});

/// Starts the listener so this device can *receive*.
///
/// Like discovery, this must run from launch rather than when a screen opens:
/// a device that only listens while its History tab is visible is not a device
/// anyone can send to.
final transferListenerProvider = FutureProvider<void>((ref) async {
  ref.keepAlive();
  final service = await ref.watch(transferServiceProvider.future);
  final started = await service.start();
  started.fold(
    (_) => ref
        .watch(loggerProvider)
        .info(
          LogCategory.transfer,
          'Listening for incoming transfers',
          context: {'port': 53318},
        ),
    (failure) =>
        ref.watch(loggerProvider).failure(LogCategory.transfer, failure),
  );
});

/// Transfers that are still in flight.
final activeTransfersProvider = StreamProvider<List<Transfer>>((ref) async* {
  ref.keepAlive();
  yield* (await ref.watch(transferServiceProvider.future)).watchActive();
});

/// Everything ever sent or received on this device, newest first.
final transferHistoryProvider = FutureProvider<List<Transfer>>((ref) async {
  final repo = ref.watch(transferRepositoryProvider);
  // Re-read whenever an active transfer changes, so a completed transfer lands
  // in History without the user having to leave and come back.
  ref.watch(activeTransfersProvider);
  final result = await repo.history(limit: 100);
  return result.fold((list) => list, (failure) => throw failure);
});

// ---------------------------------------------------------------------------
// Pairing
// ---------------------------------------------------------------------------

/// The ephemeral pairing channel.
///
/// Separate from the transfer transport on purpose: it does not request a
/// client certificate, because a device being paired for the first time cannot
/// yet be in the trust bundle (ADR-004).
final pairingChannelProvider = FutureProvider<PairingChannel>((ref) async {
  ref.keepAlive();

  final identity = (await ref.watch(deviceIdentityProvider.future)).valueOrNull;
  if (identity == null) {
    throw StateError('Cannot pair without a device identity');
  }
  final info = await ref.watch(localDeviceInfoProvider.future);

  final channel = TlsPairingChannel(
    identity: identity,
    deviceName: info.name,
    platform: info.platform,
    clock: ref.watch(clockProvider),
    logger: ref.watch(loggerProvider),
  );
  ref.onDispose(channel.dispose);
  return channel;
});

final pairingServiceProvider = FutureProvider<PairingService>((ref) async {
  ref.keepAlive();
  final service = PairingService(
    channel: await ref.watch(pairingChannelProvider.future),
    devices: ref.watch(pairedDeviceRepositoryProvider),
    clock: ref.watch(clockProvider),
    logger: ref.watch(loggerProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
