import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../providers/app_providers.dart';
import '../../theme/nexo_theme.dart';
import '../../widgets/identity_glyph.dart';
import 'pairing_controller.dart';
import 'scan_view.dart';

/// Host side of pairing: display a code for the other device to scan.
class PairingScreen extends ConsumerWidget {
  const PairingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pairingControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair a device'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(NexoSpace.lg),
              child: switch (state) {
                PairingIdle() => const _Start(),
                PairingOpening() => const _Opening(),
                PairingHosting(:final invitation) => _ShowCode(
                  invitation: invitation,
                ),
                PairingScanning() => const ScanView(),
                PairingJoining() => const _Joining(),
                PairingSucceeded(:final result) => _Succeeded(result: result),
                PairingFailed(:final failure) => _Failed(
                  message: failure.message,
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Start extends ConsumerWidget {
  const _Start();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;
    final notifier = ref.read(pairingControllerProvider.notifier);

    // Either device can take either role, but the sensible default differs:
    // a desktop has the screen, a phone has the camera. The other option stays
    // available rather than hidden, because a Mac can scan too.
    final scanFirst = Platform.isAndroid || Platform.isIOS;

    final show = FilledButton(
      onPressed: notifier.startHosting,
      child: const Text('Show a code'),
    );
    final scan = OutlinedButton(
      onPressed: notifier.startScanning,
      child: const Text('Scan a code'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pair with your other device',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: NexoSpace.md),
        Text(
          'One device shows a code, the other scans it. The code works once '
          'and expires after two minutes. Nothing goes through a server — the '
          'two devices talk directly.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: NexoSpace.lg),
        Row(
          children: scanFirst
              ? [
                  FilledButton(
                    onPressed: notifier.startScanning,
                    child: const Text('Scan a code'),
                  ),
                  const SizedBox(width: NexoSpace.sm),
                  OutlinedButton(
                    onPressed: notifier.startHosting,
                    child: const Text('Show a code'),
                  ),
                ]
              : [show, const SizedBox(width: NexoSpace.sm), scan],
        ),
      ],
    );
  }
}

class _Joining extends StatelessWidget {
  const _Joining();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: NexoSpace.xl),
      child: Column(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(height: NexoSpace.md),
          // Names the security property rather than saying "please wait".
          Text('Checking this is the right device…'),
        ],
      ),
    );
  }
}

class _Opening extends StatelessWidget {
  const _Opening();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: NexoSpace.xl),
      child: Column(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(height: NexoSpace.md),
          Text('Opening the pairing window…'),
        ],
      ),
    );
  }
}

class _ShowCode extends ConsumerWidget {
  const _ShowCode({required this.invitation});

  final PairingInvitation invitation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Scan this on your other device',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: NexoSpace.lg),
        // White plate regardless of theme: QR scanners need the light modules
        // to be genuinely light, and a dark-themed code fails to scan.
        Container(
          padding: const EdgeInsets.all(NexoSpace.md),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: PrettyQrView.data(
              data: invitation.encode(),
              decoration: const PrettyQrDecoration(
                shape: PrettyQrSmoothSymbol(color: Colors.black),
              ),
            ),
          ),
        ),
        const SizedBox(height: NexoSpace.md),
        _ExpiryCountdown(expiresAt: invitation.expiresAt),
        const SizedBox(height: NexoSpace.md),
        Text(
          'Keep this window open. The code stops working when the timer runs '
          'out, and it can only be used once.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: NexoSpace.lg),
        OutlinedButton(
          onPressed: () =>
              ref.read(pairingControllerProvider.notifier).cancel(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Counts down to the token's expiry.
///
/// A visible timer is not decoration here: the code genuinely stops working,
/// and a user who does not know that reads the failure as the app being broken.
class _ExpiryCountdown extends ConsumerStatefulWidget {
  const _ExpiryCountdown({required this.expiresAt});

  final DateTime expiresAt;

  @override
  ConsumerState<_ExpiryCountdown> createState() => _ExpiryCountdownState();
}

class _ExpiryCountdownState extends ConsumerState<_ExpiryCountdown> {
  late final Stream<void> _ticks = Stream.periodic(const Duration(seconds: 1));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<void>(
      stream: _ticks,
      builder: (context, _) {
        final left = widget.expiresAt
            .difference(ref.read(clockProvider).now())
            .inSeconds
            .clamp(0, 999);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.timer_outlined,
              size: 14,
              color: Theme.of(context).textTheme.labelSmall?.color,
            ),
            const SizedBox(width: NexoSpace.sm),
            Text(
              left > 0 ? 'Expires in ${left}s' : 'Expired',
              style: NexoType.monoSmall.copyWith(
                color: left <= 20
                    ? NexoColors.fail
                    : Theme.of(context).textTheme.labelSmall?.color,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Succeeded extends ConsumerWidget {
  const _Succeeded({required this.result});

  final PairingResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: NexoColors.ok,
              size: 20,
            ),
            const SizedBox(width: NexoSpace.sm),
            Expanded(
              child: Text(
                'Paired with ${result.peer.name}',
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: NexoSpace.lg),
        Row(
          children: [
            IdentityGlyph(fingerprint: result.peer.deviceId, size: 52),
            const SizedBox(width: NexoSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const NexoLabel('Verification code'),
                  const SizedBox(height: NexoSpace.xs),
                  Text(
                    result.shortAuthString,
                    style: NexoType.mono.copyWith(
                      fontSize: 22,
                      letterSpacing: 4,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: NexoSpace.md),
        Text(
          'The other device is showing the same six characters. If they match, '
          'these two devices are talking directly to each other and nothing is '
          'in between. Checking is optional.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: NexoSpace.lg),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _Failed extends ConsumerWidget {
  const _Failed({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.error_outline, color: NexoColors.fail, size: 20),
            const SizedBox(width: NexoSpace.sm),
            Expanded(
              child: Text(
                'Pairing did not complete',
                style: Theme.of(context).textTheme.displaySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: NexoSpace.md),
        Text(message, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: NexoSpace.lg),
        Row(
          children: [
            FilledButton(
              onPressed: () =>
                  ref.read(pairingControllerProvider.notifier).startHosting(),
              child: const Text('Show a new code'),
            ),
            const SizedBox(width: NexoSpace.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ],
    );
  }
}
