import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/providers/clock_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/di_providers.dart';
import 'features/settings/application/settings_providers.dart';

/// Cached theme instances: building them once keeps theme switches cheap.
final ThemeData _lightTheme = AppTheme.light();
final ThemeData _darkTheme = AppTheme.dark();

class GrowTrackApp extends ConsumerStatefulWidget {
  const GrowTrackApp({super.key});

  @override
  ConsumerState<GrowTrackApp> createState() => _GrowTrackAppState();
}

class _GrowTrackAppState extends ConsumerState<GrowTrackApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Enforce the 30-day Recently Deleted window once per launch, so cleanup
    // happens even if the user never opens the screen.
    Future<void>.microtask(() async {
      try {
        await ref.read(trashRepositoryProvider).cleanupExpired();
      } catch (_) {
        // A failed sweep must never prevent the app from starting.
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The date may have changed while the app was in the background.
    if (state == AppLifecycleState.resumed) {
      ref.read(dayTickProvider.notifier).refresh();
      // Recompute one-shot reminders after the app was away for a while.
      ref.read(notificationCoordinatorProvider).sync().catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    // Starts the table-driven notification sync once for the app lifetime.
    ref.watch(notificationSyncProvider);
    final themePreference = ref.watch(themeControllerProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      themeMode: themePreference.materialMode,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      routerConfig: router,
      builder: (context, child) {
        // Cap text scaling so layouts stay usable at extreme accessibility
        // settings while still honouring the user's preference.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.4,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
