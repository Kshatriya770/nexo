import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexo_security/nexo_security.dart';

import '../theme/nexo_theme.dart';

/// Renders a device fingerprint as grouped monospace text.
///
/// Grouping exists so a person can compare two of these without losing their
/// place. The full value is always shown rather than truncated — a truncated
/// fingerprint invites comparing prefixes, which is exactly the habit that
/// makes fingerprint verification worthless.
class FingerprintView extends StatelessWidget {
  const FingerprintView({
    super.key,
    required this.fingerprint,
    this.copyable = true,
  });

  final String fingerprint;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    final grouped = DeviceFingerprint.group(fingerprint);
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    final text = SelectableText(
      grouped,
      style: NexoType.monoSmall.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        letterSpacing: 0.4,
      ),
    );

    if (!copyable) return text;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: text),
        const SizedBox(width: NexoSpace.sm),
        IconButton(
          icon: const Icon(Icons.copy_rounded, size: 15),
          color: muted,
          visualDensity: VisualDensity.compact,
          tooltip: 'Copy fingerprint',
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: fingerprint));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Fingerprint copied'),
                behavior: SnackBarBehavior.floating,
                width: 240,
              ),
            );
          },
        ),
      ],
    );
  }
}
