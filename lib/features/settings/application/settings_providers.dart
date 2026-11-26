import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';

/// Theme mode is read synchronously from SharedPreferences at startup and then
/// persisted to both stores.
class ThemeController extends Notifier<ThemePreference> {
  @override
  ThemePreference build() => ref.watch(settingsRepositoryProvider).theme;

  Future<void> setTheme(ThemePreference preference) async {
    state = preference;
    await ref.read(settingsRepositoryProvider).setTheme(preference);
  }

  ThemeMode get material => state.materialMode;
}

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemePreference>(ThemeController.new);

/// Reactive settings row straight from Drift.
final settingsStreamProvider = StreamProvider<UserSetting?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSettings(),
);

/// Notification permission state, queried from the OS on demand.
final notificationPermissionProvider = FutureProvider<bool>((ref) {
  return ref.watch(notificationServiceProvider).areNotificationsEnabled();
});
