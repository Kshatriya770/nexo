import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../theme/nexo_theme.dart';
import 'pairing_controller.dart';

/// Joiner side: read the code shown on the other device.
///
/// The scanner fires repeatedly while a code is in frame. Redeeming twice
/// would spend the single-use token and report failure on a pairing that
/// actually succeeded, so submission is latched here as well as in the
/// controller — the camera is the one input that cannot be trusted to fire once.
class ScanView extends ConsumerStatefulWidget {
  const ScanView({super.key});

  @override
  ConsumerState<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends ConsumerState<ScanView> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _submitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_submitted) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (raw == null) return;

    _submitted = true;
    unawaited(_controller.stop());
    ref.read(pairingControllerProvider.notifier).submitScannedPayload(raw);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Point the camera at the code',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: NexoSpace.lg),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 1,
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              // A camera that cannot start is a normal condition — permission
              // may be denied — not a crash. Say what to do about it.
              errorBuilder: (context, error) =>
                  _CameraUnavailable(error: error),
            ),
          ),
        ),
        const SizedBox(height: NexoSpace.md),
        Text(
          'The other device is showing a code for two minutes. Nothing is sent '
          'anywhere until both devices agree.',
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

class _CameraUnavailable extends StatelessWidget {
  const _CameraUnavailable({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;

    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(NexoSpace.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: NexoColors.fail,
              size: 20,
            ),
            const SizedBox(height: NexoSpace.sm),
            Text(
              denied ? 'Camera access is off' : 'The camera is unavailable',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: NexoSpace.xs),
            Text(
              denied
                  ? 'Nexo needs the camera only to read the pairing code. '
                        'Turn it on in Settings, then try again.'
                  : 'Nexo could not start the camera. You can still pair by '
                        'showing a code from this device instead.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
