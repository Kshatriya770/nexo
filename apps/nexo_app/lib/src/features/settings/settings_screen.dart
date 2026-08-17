import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../shell/nexo_shell.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(deviceIdentityProvider);
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return NexoPage(
      title: 'Settings',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NexoLabel('Security'),
          const SizedBox(height: NexoSpace.sm),
          Container(
            padding: const EdgeInsets.all(NexoSpace.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Device identity',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: NexoSpace.xs),
                Text(
                  'This device holds a private key that no other device — and '
                  'no server — ever sees. It is stored in the system keychain.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: muted),
                ),
                const SizedBox(height: NexoSpace.md),
                Row(
                  children: [
                    Icon(
                      identity.value?.isOk ?? false
                          ? Icons.check_circle_outline
                          : Icons.pending_outlined,
                      size: 15,
                      color: identity.value?.isOk ?? false
                          ? NexoColors.ok
                          : muted,
                    ),
                    const SizedBox(width: NexoSpace.sm),
                    Text(
                      identity.value?.isOk ?? false
                          ? 'Identity ready'
                          : 'Identity not available',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: NexoSpace.md),
                Divider(color: Theme.of(context).colorScheme.outline),
                const SizedBox(height: NexoSpace.md),
                Text(
                  'Reset identity',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: NexoSpace.xs),
                Text(
                  'Generates a new key. Every device you have paired with will '
                  'no longer recognise this one, and you will need to pair '
                  'again. There is no way to undo this.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: muted),
                ),
                const SizedBox(height: NexoSpace.md),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: NexoColors.fail,
                    side: BorderSide(
                      color: NexoColors.fail.withValues(alpha: 0.5),
                    ),
                  ),
                  onPressed: () => _confirmReset(context, ref),
                  child: const Text('Reset identity'),
                ),
              ],
            ),
          ),
          const SizedBox(height: NexoSpace.xl),
          const NexoLabel('About'),
          const SizedBox(height: NexoSpace.sm),
          Text(
            'Nexo moves things between devices you own. It prefers a direct '
            'connection on your local network and never sends your content '
            'through a server to do it.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  /// Destructive and irreversible, so it asks first and names the consequence
  /// rather than saying "are you sure?".
  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset this device’s identity?'),
        content: const Text(
          'Every device you have paired with will stop trusting this one. '
          'You will need to pair them again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: NexoColors.fail),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset identity'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final service = await ref.read(deviceIdentityServiceProvider.future);
    final result = await service.reset();
    ref.invalidate(deviceIdentityProvider);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          result.isOk
              ? 'Identity reset. A new one has been generated.'
              : 'Could not reset the identity: '
                    '${result.failureOrNull?.message ?? 'unknown error'}',
        ),
      ),
    );
  }
}
