import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/theme/app_spacing.dart';
import '../../tasks/presentation/quick_capture_sheet.dart';

/// Bottom navigation shell. IndexedStack keeps each tab's scroll position and
/// notifier state alive while switching tabs.
///
/// Stage 6 organises the app into five destinations: Today, Planner, Focus,
/// Growth and Profile. Secondary screens (tasks, analytics, journal, search
/// and settings detail) stay on top-level routes so old links keep working.
class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  /// Wide surfaces (landscape phones, tablets, split screen) use a side rail.
  /// A five-item bottom bar would otherwise consume most of the short landscape
  /// viewport and leave lists barely scrollable.
  static const double railBreakpoint = 720;

  static const List<(IconData, IconData, String)> _destinations = [
    (Icons.wb_sunny_outlined, Icons.wb_sunny_rounded, 'Today'),
    (Icons.view_timeline_outlined, Icons.view_timeline_rounded, 'Planner'),
    (
      Icons.center_focus_weak_rounded,
      Icons.center_focus_strong_rounded,
      'Focus',
    ),
    (Icons.auto_graph_outlined, Icons.auto_graph_rounded, 'Growth'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    // Only Today has no primary action of its own, so it gets quick capture.
    final fab = navigationShell.currentIndex == 0
        ? FloatingActionButton.small(
            tooltip: 'Quick capture a task',
            onPressed: () => showQuickCaptureSheet(context),
            child: const Icon(Icons.bolt_rounded),
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= railBreakpoint;
        if (useRail) {
          return Scaffold(
            floatingActionButton: fab,
            body: SafeArea(
              right: false,
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: navigationShell.currentIndex,
                    labelType: NavigationRailLabelType.selected,
                    minWidth: 78,
                    groupAlignment: -0.55,
                    destinations: [
                      for (final (icon, selected, label) in _destinations)
                        NavigationRailDestination(
                          icon: Icon(icon),
                          selectedIcon: Icon(selected),
                          label: Text(label),
                        ),
                    ],
                    onDestinationSelected: (index) =>
                        _selectBranch(context, index),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: navigationShell),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: navigationShell,
          floatingActionButton: fab,
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                child: NavigationBar(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: (index) =>
                      _selectBranch(context, index),
                  destinations: [
                    for (final (icon, selected, label) in _destinations)
                      NavigationDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(selected),
                        label: label,
                        tooltip: label,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _selectBranch(BuildContext context, int index) {
    final reselecting = index == navigationShell.currentIndex;
    navigationShell.goBranch(index, initialLocation: reselecting);
  }
}

/// Shared helper to open a root route from a nested screen.
void openRoot(BuildContext context, String path) =>
    AppNavigation.push(context, path);
