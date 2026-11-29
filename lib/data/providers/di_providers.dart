import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/quote_api.dart';
import '../database/app_database.dart';
import '../repositories/achievement_repository.dart';
import '../repositories/focus_repository.dart';
import '../repositories/goal_repository.dart';
import '../repositories/journal_repository.dart';
import '../repositories/mood_repository.dart';
import '../repositories/productivity_repository.dart';
import '../repositories/profile_repository.dart';
import '../repositories/quote_repository.dart';
import '../repositories/schedule_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/task_repository.dart';
import '../services/notification_service.dart';

/// Overridden in `main()` with the real instance so startup values such as the
/// theme and onboarding flag can be read synchronously.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main()',
  ),
);

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

// DAOs -----------------------------------------------------------------------

final taskDaoProvider = Provider((ref) => ref.watch(databaseProvider).taskDao);
final productivityDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).productivityDao,
);
final moodDaoProvider = Provider((ref) => ref.watch(databaseProvider).moodDao);
final journalDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).journalDao,
);
final goalDaoProvider = Provider((ref) => ref.watch(databaseProvider).goalDao);
final achievementDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).achievementDao,
);
final settingsDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).settingsDao,
);
final scheduleDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).scheduleDao,
);
final focusDaoProvider = Provider(
  (ref) => ref.watch(databaseProvider).focusDao,
);

// Repositories ---------------------------------------------------------------

final taskRepositoryProvider = Provider(
  (ref) => TaskRepository(ref.watch(taskDaoProvider)),
);

final productivityRepositoryProvider = Provider(
  (ref) => ProductivityRepository(ref.watch(productivityDaoProvider)),
);

final moodRepositoryProvider = Provider(
  (ref) => MoodRepository(ref.watch(moodDaoProvider)),
);

final journalRepositoryProvider = Provider(
  (ref) => JournalRepository(ref.watch(journalDaoProvider)),
);

final goalRepositoryProvider = Provider(
  (ref) => GoalRepository(ref.watch(goalDaoProvider)),
);

final achievementRepositoryProvider = Provider(
  (ref) => AchievementRepository(ref.watch(achievementDaoProvider)),
);

final scheduleRepositoryProvider = Provider(
  (ref) => ScheduleRepository(ref.watch(scheduleDaoProvider)),
);

final focusRepositoryProvider = Provider(
  (ref) => FocusRepository(ref.watch(focusDaoProvider)),
);

final settingsRepositoryProvider = Provider(
  (ref) => SettingsRepository(
    ref.watch(settingsDaoProvider),
    ref.watch(databaseProvider),
    ref.watch(sharedPreferencesProvider),
  ),
);

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(settingsRepositoryProvider)),
);

final quoteApiProvider = Provider<QuoteApi>((ref) {
  return QuoteApi(createQuoteDio());
});

final quoteRepositoryProvider = Provider(
  (ref) => QuoteRepository(
    ref.watch(quoteApiProvider),
    ref.watch(sharedPreferencesProvider),
  ),
);

// Services -------------------------------------------------------------------

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);
