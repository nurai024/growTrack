import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/app_date.dart';
import '../../domain/streak_calculator.dart';
import '../database/app_database.dart';
import 'notification_service.dart';

/// Schedules Workmanager jobs and implements the background isolate.
///
/// The periodic job runs even when the app is closed. It:
/// 1. reads the user's reminder preferences from SQLite,
/// 2. unlocks any achievements that were reached (a real database write),
/// 3. posts a reminder notification (task / journal / mood).
class BackgroundService {
  const BackgroundService._();

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  /// Called once from `main`.
  static Future<void> initialise() async {
    if (!_supported) return;
    await Workmanager().initialize(backgroundCallbackDispatcher);
  }

  /// Registers the periodic background check. 15 minutes is Android's minimum
  /// periodic interval; it is used here so a live demo can show the job firing
  /// while the app is closed.
  static Future<void> registerDailyReminder() async {
    if (!_supported) return;
    await Workmanager().registerPeriodicTask(
      AppConstants.dailyReminderTask,
      AppConstants.dailyReminderTask,
      frequency: const Duration(minutes: 15),
      initialDelay: const Duration(minutes: 1),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
  }

  static Future<void> cancelReminder() async {
    if (!_supported) return;
    await Workmanager().cancelByUniqueName(AppConstants.dailyReminderTask);
  }

  /// Runs the same work immediately so it can be demonstrated from settings
  /// without waiting for the next periodic window.
  static Future<void> runReminderNow() => _runReminder();

  static Future<bool> _runReminder() async {
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase();
    try {
      final settings = await db.settingsDao.ensureRow();

      // 1. Real database write: unlock achievements reached in the background.
      final records = await db.productivityDao.watchAll().first;
      final productiveDays = records
          .where(
            (record) =>
                record.usefulHours + record.unproductiveHours > 0 &&
                (record.usefulHours /
                            (record.usefulHours + record.unproductiveHours)) *
                        100 >=
                    AppConstants.productiveDayThreshold,
          )
          .map((record) => AppDate.dateOnly(record.date))
          .toSet();
      final streak = StreakCalculator.compute(productiveDays);
      final unlocked = await db.achievementDao.unlockForProductiveDays(
        streak.totalProductiveDays,
      );

      // 2. Notification based on the user's preferences.
      final today = AppDate.today();
      final openTasks = await db.taskDao.openTasksDueWithin(2);
      final journal = await db.journalDao.findByDay(today);
      final mood = await db.moodDao.findByDay(today);

      final notifications = NotificationService.instance;
      if (settings.taskReminders && openTasks.isNotEmpty) {
        final label = openTasks.length == 1
            ? '"${openTasks.first.title}" is waiting.'
            : '${openTasks.length} tasks are due soon.';
        await notifications.showReminder(
          title: 'Today\'s focus',
          body: label,
          id: 1001,
        );
      } else if (settings.journalReminder && journal == null) {
        await notifications.showReminder(
          title: 'Memorable moment of the day',
          body: 'Take two minutes to capture what you learned today.',
          id: 1002,
        );
      } else if (settings.moodReminder && mood == null) {
        await notifications.showReminder(
          title: 'How are you feeling?',
          body: 'Log your mood to keep your statistics accurate.',
          id: 1003,
        );
      }

      if (unlocked.isNotEmpty) {
        await notifications.showReminder(
          title: 'Achievement unlocked: ${unlocked.first.title}',
          body: unlocked.first.description,
          id: 1004,
        );
      }

      await prefs.setString(
        AppConstants.prefLastNotificationDate,
        AppDate.isoDay(DateTime.now()),
      );
      return true;
    } finally {
      await db.close();
    }
  }
}

/// Entry point for the background isolate. Must be a top-level function
/// annotated with `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await NotificationService.instance.init();
    try {
      await BackgroundService.runReminderNow();
      return true;
    } catch (_) {
      return false;
    }
  });
}
