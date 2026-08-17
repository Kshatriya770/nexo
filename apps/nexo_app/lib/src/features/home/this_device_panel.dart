import 'package:flutter/material.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../../theme/nexo_theme.dart';
import '../../widgets/fingerprint_view.dart';
import '../../widgets/identity_glyph.dart';

/// This device's real, generated identity.
///
/// The fingerprint is shown in full rather than summarised. It is the thing
/// that makes Nexo's security model legible: a peer is trusted because its
/// certificate hashes to a value the user can see, not because a server said so.
class ThisDevicePanel extends StatelessWidget {
  const ThisDevicePanel({
    super.key,
    required this.identity,
    required this.name,
    required this.platform,
  });

  final DeviceIdentity identity;
  final String name;
  final DevicePlatform platform;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return Container(
      padding: const EdgeInsets.all(NexoSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              IdentityGlyph(
                fingerprint: identity.deviceId,
                isLocal: true,
                size: 56,
              ),
              const SizedBox(width: NexoSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _platformLabel(platform),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: NexoSpace.md),
          Divider(color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: NexoSpace.md),
          const NexoLabel('Fingerprint'),
          const SizedBox(height: NexoSpace.xs),
          FingerprintView(fingerprint: identity.deviceId),
          const SizedBox(height: NexoSpace.sm),
          Text(
            'Another device will show this same shape and code when it pairs '
            'with you. If they match, you are talking to the right machine.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  static String _platformLabel(DevicePlatform p) => switch (p) {
    DevicePlatform.macos => 'macOS',
    DevicePlatform.android => 'Android',
    DevicePlatform.windows => 'Windows',
    DevicePlatform.linux => 'Linux',
    DevicePlatform.ios => 'iOS',
    DevicePlatform.unknown => 'Unsupported platform',
  };
}
