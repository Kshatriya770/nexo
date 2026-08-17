import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/shell/nexo_shell.dart';
import 'providers/app_providers.dart';
import 'theme/nexo_theme.dart';

class NexoApp extends ConsumerWidget {
  const NexoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Fire-and-observe: requeues sync items that were in flight when the app
    // was last killed. Without a caller these stay claimed forever and the
    // queue quietly stops draining — a failure with no visible cause. Watched
    // rather than read so it actually runs, and failures are logged inside.
    ref.watch(startupRecoveryProvider);

    // Discovery starts at launch, not when the Devices screen happens to be
    // opened. Advertising is how *other* devices find this one, so gating it
    // on a screen the user may never visit would make this device invisible on
    // the network while appearing perfectly healthy locally.
    ref.watch(discoveryRunnerProvider);

    // Subscribe to the results from launch as well. A peer announces itself
    // once and then not again for its TTL, so a listener attached only when
    // the Devices screen opens would miss every peer that appeared before
    // then — and show an empty list for up to ninety seconds while the device
    // was in fact right there.
    ref.watch(discoveredPeersProvider);

    // Same reasoning for the transfer listener: a device that only accepts
    // connections while its History tab happens to be open is not a device
    // anyone can send to.
    ref.watch(transferListenerProvider);

    return MaterialApp(
      title: 'Nexo',
      debugShowCheckedModeBanner: false,
      theme: NexoTheme.light(),
      darkTheme: NexoTheme.dark(),
      home: const NexoShell(),
    );
  }
}
