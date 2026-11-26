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

/// Reactive settings row straight from Drift. The singleton row is created
/// first, so consumers always receive a non-null value.
final settingsStreamProvider = StreamProvider<UserSetting>((ref) async* {
  final repository = ref.watch(settingsRepositoryProvider);
  await repository.ensureRow();
  await for (final settings in repository.watchSettings()) {
    if (settings != null) yield settings;
  }
});

/// Notification permission state, queried from the OS on demand.
final notificationPermissionProvider = FutureProvider<bool>((ref) {
  return ref.watch(notificationServiceProvider).areNotificationsEnabled();
});
