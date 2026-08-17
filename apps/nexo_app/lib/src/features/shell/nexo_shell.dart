import 'package:flutter/material.dart';

import '../../theme/nexo_theme.dart';
import '../devices/devices_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../settings/settings_screen.dart';

/// Top-level navigation.
///
/// Only destinations that actually do something are listed. Clipboard (M5) and
/// Developer Tools (M11) are deliberately absent rather than present-and-empty:
/// a navigation entry is a promise, and an empty one misrepresents what the
/// product currently does.
class NexoShell extends StatefulWidget {
  const NexoShell({super.key});

  @override
  State<NexoShell> createState() => _NexoShellState();
}

class _NexoShellState extends State<NexoShell> {
  int _index = 0;

  static const _destinations = <_Destination>[
    _Destination('Home', Icons.circle_outlined, Icons.circle),
    _Destination('Devices', Icons.devices_outlined, Icons.devices),
    _Destination('History', Icons.history_outlined, Icons.history),
    _Destination('Settings', Icons.tune_outlined, Icons.tune),
  ];

  Widget get _body => switch (_index) {
    0 => const HomeScreen(),
    1 => const DevicesScreen(),
    2 => const HistoryScreen(),
    _ => const SettingsScreen(),
  };

  @override
  Widget build(BuildContext context) {
    // A rail on anything desktop-sized, a bar on a phone. Nexo runs on both and
    // the same layout would be wrong on one of them.
    final wide = MediaQuery.sizeOf(context).width >= 720;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              indicatorColor: NexoColors.local.withValues(alpha: 0.16),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon, color: NexoColors.local),
                    label: Text(d.label),
                  ),
              ],
            ),
            VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outline,
            ),
            Expanded(child: _body),
          ],
        ),
      );
    }

    return Scaffold(
      body: _body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon, color: NexoColors.local),
              label: d.label,
            ),
        ],
      ),
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Shared page frame: a title, generous margins, and nothing else.
class NexoPage extends StatelessWidget {
  const NexoPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          NexoSpace.lg,
          NexoSpace.xl,
          NexoSpace.lg,
          NexoSpace.xl,
        ),
        children: [
          Text(title, style: Theme.of(context).textTheme.displaySmall),
          if (subtitle != null) ...[
            const SizedBox(height: NexoSpace.sm),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).textTheme.labelSmall?.color,
              ),
            ),
          ],
          const SizedBox(height: NexoSpace.lg),
          child,
        ],
      ),
    );
  }
}

/// An empty state that tells the user what to do next, not merely that there is
/// nothing here.
class NexoEmptyState extends StatelessWidget {
  const NexoEmptyState({
    super.key,
    required this.headline,
    required this.body,
    this.action,
  });

  final String headline;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.labelSmall?.color;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: NexoSpace.lg,
        vertical: NexoSpace.xl,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: NexoSpace.sm),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: muted),
          ),
          if (action != null) ...[
            const SizedBox(height: NexoSpace.md),
            Align(alignment: Alignment.centerLeft, child: action!),
          ],
        ],
      ),
    );
  }
}
