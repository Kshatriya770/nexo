import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../../widgets/fingerprint_view.dart';
import '../../widgets/identity_glyph.dart';
import '../pairing/pairing_screen.dart';
import '../send/send_screen.dart';
import '../shell/nexo_shell.dart';

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(pairedDevicesProvider);

    return NexoPage(
      title: 'Devices',
      subtitle: 'Devices you have paired with this one.',
      child: switch (devices) {
        AsyncLoading() => const Padding(
          padding: EdgeInsets.symmetric(vertical: NexoSpace.lg),
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        AsyncError(:final error) => NexoEmptyState(
          headline: 'Could not read paired devices',
          body: 'The local database could not be opened. $error',
        ),
        AsyncData(:final value) =>
          value.isEmpty
              ? _Empty(onPair: () => _openPairing(context))
              : _DeviceList(
                  devices: value,
                  reachable:
                      ref.watch(discoveredPeersProvider).value ?? const {},
                  onPair: () => _openPairing(context),
                ),
      },
    );
  }

  void _openPairing(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PairingScreen()));
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onPair});

  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) {
    return NexoEmptyState(
      headline: 'No devices paired yet',
      body:
          'Pairing shows a code on this device that you scan with the other '
          'one. After that they find each other automatically on the same '
          'network.',
      action: FilledButton(
        onPressed: onPair,
        child: const Text('Pair a device'),
      ),
    );
  }
}

class _DeviceList extends StatelessWidget {
  const _DeviceList({
    required this.devices,
    required this.reachable,
    required this.onPair,
  });

  final List<PairedDevice> devices;
  final Map<String, DiscoveredDevice> reachable;
  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final device in devices) ...[
          _DeviceTile(
            device: device,
            seenOnNetwork: reachable[device.deviceId],
          ),
          const SizedBox(height: NexoSpace.sm),
        ],
        const SizedBox(height: NexoSpace.md),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: onPair,
            child: const Text('Pair another device'),
          ),
        ),
      ],
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device, this.seenOnNetwork});

  final PairedDevice device;

  /// Non-null when discovery has seen this device advertising.
  ///
  /// Discovery is unauthenticated, so this means only "something here claims
  /// that fingerprint" — enough to say *reachable*, never enough to say
  /// *trusted*. Trust is decided by the TLS handshake.
  final DiscoveredDevice? seenOnNetwork;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => SendScreen(peer: device))),
      child: Container(
        padding: const EdgeInsets.all(NexoSpace.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IdentityGlyph(fingerprint: device.deviceId, size: 44),
                const SizedBox(width: NexoSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (seenOnNetwork != null) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: NexoColors.ok,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: NexoSpace.sm),
                          ],
                          Text(
                            // "Not seen" rather than "offline": discovery can be
                            // blocked by the network or by a permission, and the
                            // device may be perfectly reachable by address. Nexo
                            // reports what it observed, not what it inferred.
                            seenOnNetwork != null
                                ? '${device.platform.wire.toLowerCase()} · on this network'
                                : '${device.platform.wire.toLowerCase()} · not seen',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexoSpace.sm),
            FingerprintView(fingerprint: device.deviceId, copyable: false),
            const SizedBox(height: NexoSpace.sm),
            Row(
              children: [
                Icon(Icons.north_east, size: 13, color: muted),
                const SizedBox(width: NexoSpace.xs),
                Text(
                  'Tap to send',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: muted, fontSize: 12.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
