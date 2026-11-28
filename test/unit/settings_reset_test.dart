import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/app_constants.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/settings_repository.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase database;
  late SharedPreferences preferences;
  late SettingsRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefOnboardingDone: true,
      AppConstants.prefSignedInUser: 'Anna',
      AppConstants.prefThemeMode: ThemePreference.light.dbValue,
      AppConstants.prefCachedQuote: '{"quote":"cached"}',
      AppConstants.prefLastNotificationDate: '2026-11-20',
      AppConstants.reminderSentKey('tasks'): '2026-11-20',
    });
    preferences = await SharedPreferences.getInstance();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = SettingsRepository(
      database.settingsDao,
      database,
      preferences,
    );
  });

  tearDown(() async => database.close());

  test(
    'reset everything clears the theme preference as well as the data',
    () async {
      await repository.setUsername('Anna');
      await repository.setSignedInUser('Anna');
      await database
          .into(database.tasks)
          .insert(
            TasksCompanion.insert(
              title: 'Temporary task',
              category: TaskCategory.study,
              priority: TaskPriority.medium,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await repository.resetEverything();

      expect(preferences.getBool(AppConstants.prefOnboardingDone), isNull);
      expect(preferences.getString(AppConstants.prefSignedInUser), isNull);
      expect(preferences.getInt(AppConstants.prefThemeMode), isNull);
      expect(preferences.getString(AppConstants.prefCachedQuote), isNull);
      expect(
        preferences.getString(AppConstants.prefLastNotificationDate),
        isNull,
      );
      expect(
        preferences.getString(AppConstants.reminderSentKey('tasks')),
        isNull,
      );

      final settings = await database.settingsDao.getSettings();
      expect(settings!.username, isEmpty);
      expect(settings.onboardingDone, isFalse);
      expect(settings.themeMode, ThemePreference.dark);

      final tasks = await database.select(database.tasks).get();
      expect(tasks, isEmpty);
    },
  );

  test('reset statistics keeps profile and theme preferences', () async {
    await repository.setTheme(ThemePreference.light);
    await repository.setUsername('Anna');

    await repository.resetStatistics();

    expect(
      preferences.getInt(AppConstants.prefThemeMode),
      ThemePreference.light.dbValue,
    );
    expect(preferences.getBool(AppConstants.prefOnboardingDone), isTrue);
    final settings = await database.settingsDao.getSettings();
    expect(settings!.username, 'Anna');
    expect(settings.themeMode, ThemePreference.light);
  });
}
