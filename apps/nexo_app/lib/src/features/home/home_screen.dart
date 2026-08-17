import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../../widgets/identity_glyph.dart';
import '../shell/nexo_shell.dart';
import 'this_device_panel.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(deviceIdentityProvider);
    final info = ref.watch(localDeviceInfoProvider);

    return NexoPage(
      title: 'Nexo',
      subtitle: 'Connect your devices. Move anything.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NexoLabel('This device'),
          const SizedBox(height: NexoSpace.sm),
          switch (identity) {
            AsyncLoading() => const _IdentityLoading(),
            AsyncError(:final error) => _IdentityError(message: '$error'),
            AsyncData(:final value) => value.fold(
              (id) => ThisDevicePanel(
                identity: id,
                name: info.value?.name ?? 'This device',
                platform: info.value?.platform ?? DevicePlatform.unknown,
              ),
              (failure) => _IdentityError(message: failure.message),
            ),
          },
          const SizedBox(height: NexoSpace.xl),
          const NexoLabel('Paired devices'),
          const SizedBox(height: NexoSpace.sm),
          const NexoEmptyState(
            headline: 'No devices paired yet',
            body:
                'Pairing scans a QR code on one device with the camera on '
                'the other. Nexo then trusts only that exact device, and only '
                'on your local network.',
          ),
        ],
      ),
    );
  }
}

class _IdentityLoading extends StatelessWidget {
  const _IdentityLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(NexoSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: NexoSpace.md),
          Text(
            // First launch generates a keypair and certificate, which is not
            // instant. Say what is happening rather than showing a bare spinner.
            'Generating this device’s identity…',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Identity failure is recoverable and the message says how — per PRD §42 an
/// error names what happened and what to do, never "something went wrong".
class _IdentityError extends ConsumerWidget {
  const _IdentityError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(NexoSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NexoColors.fail.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline, size: 16, color: NexoColors.fail),
              const SizedBox(width: NexoSpace.sm),
              Text(
                'Nexo could not create this device’s identity',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: NexoColors.fail),
              ),
            ],
          ),
          const SizedBox(height: NexoSpace.sm),
          Text(
            'Without an identity this device cannot pair or transfer. '
            'This usually means the system keychain is unavailable.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: NexoSpace.sm),
          SelectableText(message, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: NexoSpace.md),
          FilledButton(
            onPressed: () => ref.invalidate(deviceIdentityProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

/// Shown wherever a peer would appear, so the local/peer colour pairing is
/// legible before any device is actually paired.
class PeerGlyphPlaceholder extends StatelessWidget {
  const PeerGlyphPlaceholder({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Icon(
          Icons.add,
          size: size * 0.32,
          color: Theme.of(context).textTheme.labelSmall?.color,
        ),
      ),
    );
  }
}

/// Re-exported so screens can show a peer glyph without importing the widget
/// directly; keeps the local/peer distinction in one place.
IdentityGlyph peerGlyph(String fingerprint, {double size = 56}) =>
    IdentityGlyph(fingerprint: fingerprint, size: size);
