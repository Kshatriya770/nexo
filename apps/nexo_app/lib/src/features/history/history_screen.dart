import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../shell/nexo_shell.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(transferHistoryProvider);
    final selfId = ref
        .watch(deviceIdentityProvider)
        .value
        ?.valueOrNull
        ?.deviceId;

    return NexoPage(
      title: 'History',
      subtitle: 'Everything sent and received, kept on this device.',
      child: switch (history) {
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
          headline: 'Could not read history',
          body: '$error',
        ),
        AsyncData(:final value) =>
          value.isEmpty
              ? const NexoEmptyState(
                  headline: 'Nothing transferred yet',
                  body:
                      'Open Devices, tap a paired device and send something. '
                      'History is stored on this device and works with no '
                      'internet connection.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final t in value) ...[
                      _TransferTile(transfer: t, selfDeviceId: selfId),
                      const SizedBox(height: NexoSpace.sm),
                    ],
                  ],
                ),
      },
    );
  }
}

class _TransferTile extends StatelessWidget {
  const _TransferTile({required this.transfer, this.selfDeviceId});

  final Transfer transfer;
  final String? selfDeviceId;

  bool get _outgoing => transfer.senderDeviceId == selfDeviceId;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;
    final text = transfer.metadata.extra['text'];

    return Container(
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
              Icon(
                _outgoing ? Icons.north_east : Icons.south_west,
                size: 15,
                // Direction uses the same local/peer language as the rest of
                // the app: outgoing is ours, incoming came from a peer.
                color: _outgoing ? NexoColors.local : NexoColors.peer,
              ),
              const SizedBox(width: NexoSpace.sm),
              Text(
                _outgoing ? 'Sent' : 'Received',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              _StatusChip(status: transfer.status),
            ],
          ),
          if (text != null) ...[
            const SizedBox(height: NexoSpace.sm),
            SelectableText(
              text,
              maxLines: 6,
              style: NexoType.monoSmall.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: NexoSpace.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copy'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      behavior: SnackBarBehavior.floating,
                      width: 160,
                      content: Text('Copied'),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: NexoSpace.xs),
          Text(
            '${transfer.type.name} · ${_bytes(transfer.sizeBytes)} · '
            '${_when(transfer.createdAt)}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: muted, fontSize: 12.5),
          ),
          if (transfer.failure != null) ...[
            const SizedBox(height: NexoSpace.xs),
            Text(
              transfer.failure!.message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: NexoColors.fail, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  static String _bytes(int n) {
    if (n < 0) return 'unknown size';
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
    return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String _when(DateTime t) {
    final local = t.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final TransferStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      TransferStatus.completed => ('done', NexoColors.ok),
      TransferStatus.failed => ('failed', NexoColors.fail),
      TransferStatus.cancelled => ('cancelled', NexoColors.fail),
      TransferStatus.paused => ('paused', NexoColors.peer),
      _ => (status.name, NexoColors.local),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: color.withValues(alpha: 0.14),
      ),
      child: Text(
        label,
        style: NexoType.label.copyWith(color: color, fontSize: 10),
      ),
    );
  }
}
