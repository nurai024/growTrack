import 'dart:async';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/enums.dart';
import '../../core/utils/app_date.dart';
import '../../domain/notification_plan.dart';
import '../../domain/reminder_policy.dart';
import '../database/app_database.dart';
import 'notification_service.dart';

/// Turns database rows into scheduled Android notifications, and keeps the
/// scheduled set in sync with edits.
///
/// Delivery is owned by the OS (zonedSchedule). Workmanager is only used for
/// the coarse daily check that also refreshes the next day's one-shot
/// notifications; it is never used as a timer.
class NotificationCoordinator {
  NotificationCoordinator({
    required this.database,
    required this.service,
    this.preferences,
  });

  final AppDatabase database;
  final NotificationService service;
  final SharedPreferences? preferences;

  static const String _scheduledIdsKey = 'scheduled_notification_ids';

  /// Recomputes the whole notification plan. Stale managed notifications are
  /// cancelled before new ones are scheduled, which is what prevents both
  /// duplicates and notifications for deleted records.
  Future<void> sync() async {
    final settings = await database.settingsDao.ensureRow();
    if (!await service.areNotificationsEnabled()) {
      await _cancelManaged();
      return;
    }
    await service.initializeTimezones();
    final now = DateTime.now();
    final today = AppDate.today();

    final tasks = await database.taskDao.tasksWithReminders();
    final blocks = await database.scheduleDao.blocksWithReminders(today);
    final habits = await database.habitDao.reminderHabits();
    final openTasks = await database.taskDao.openTasksDueWithin(2);
    final journal = await database.journalDao.findByDay(today);
    final mood = await database.moodDao.findByDay(today);

    var habitsDueToday = 0;
    for (final habit in habits) {
      final bit = 1 << (today.weekday - 1);
      if (habit.weekdays & bit != 0 && habit.restWeekdays & bit == 0) {
        final entry = await database.habitDao.entryOn(habit.id, today);
        final target = habit.targetValue <= 0 ? 1.0 : habit.targetValue;
        if (entry == null || entry.value < target) habitsDueToday++;
      }
    }

    final plan = NotificationPlanner.build(
      location: service.location,
      now: now,
      settings: ReminderSettings(
        tasksEnabled: settings.taskReminders,
        journalEnabled: settings.journalReminder,
        moodEnabled: settings.moodReminder,
        habitsEnabled: settings.habitReminders,
        blocksEnabled: settings.blockReminders,
        taskMinute: _minuteOf(settings.taskReminderTime),
        journalMinute: _minuteOf(settings.journalReminderTime),
        moodMinute: _minuteOf(settings.moodReminderTime),
        habitMinute: _minuteOf(settings.habitReminderTime),
        journalLoggedToday: journal != null,
        moodLoggedToday: mood != null,
        openTasksDueSoon: openTasks.length,
        habitsDueToday: habitsDueToday,
      ),
      tasks: [
        for (final task in tasks)
          TaskReminderInput(
            id: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            minuteOfDay: task.reminderMinutes,
          ),
      ],
      blocks: [
        for (final block in blocks)
          BlockReminderInput(
            id: block.id,
            title: block.title,
            date: block.date,
            startMinute: block.startMinute,
            reminderMinutes: block.reminderMinutes,
          ),
      ],
      habits: [
        // The category switch disables every habit reminder; each habit also
        // has its own opt-in, so both must agree before anything is scheduled.
        if (settings.habitReminders)
          for (final habit in habits)
            HabitReminderInput(
              id: habit.id,
              title: habit.title,
              weekdays: habit.weekdays,
              restWeekdays: habit.restWeekdays,
              minuteOfDay: habit.reminderMinutes,
              startDate: habit.startDate,
            ),
      ],
    );

    await _cancelStale(plan.map((item) => item.id).toSet());
    for (final item in plan) {
      await service.scheduleAt(
        id: item.id,
        group: item.group,
        title: item.title,
        body: item.body,
        when: item.when,
        repeatDaily: item.repeatDaily,
        repeatWeekly: item.repeatWeekly,
      );
    }
    await _rememberIds(plan.map((item) => item.id).toSet());
  }

  /// Schedules the completion alert for the running focus block. Called by the
  /// focus controller on start/resume and cancelled on pause/cancel.
  Future<void> scheduleFocusCompletion({
    required FocusSession session,
    required int remainingSeconds,
    required bool enabled,
  }) async {
    if (!enabled) {
      await service.cancel(NotificationPlanner.focusId);
      return;
    }
    if (session.status != FocusStatus.running || remainingSeconds <= 0) {
      await service.cancel(NotificationPlanner.focusId);
      return;
    }
    await service.initializeTimezones();
    final when = DateTime.now().add(Duration(seconds: remainingSeconds));
    await service.scheduleAt(
      id: NotificationPlanner.focusId,
      group: NotificationGroup.focus,
      title: session.phase.isBreak
          ? 'Break finished'
          : 'Focus session complete',
      body: session.phase.isBreak
          ? 'Ready for another focused block?'
          : 'Nice work. Take a short break before the next block.',
      when: when,
    );
  }

  Future<void> cancelFocusCompletion() =>
      service.cancel(NotificationPlanner.focusId);

  Future<Set<int>> _readIds() async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    return (prefs.getStringList(_scheduledIdsKey) ?? const [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
  }

  Future<void> _rememberIds(Set<int> ids) async {
    final prefs = preferences ?? await SharedPreferences.getInstance();
    await prefs.setStringList(
      _scheduledIdsKey,
      ids.map((id) => id.toString()).toList(),
    );
  }

  Future<void> _cancelStale(Set<int> desired) async {
    final previous = await _readIds();
    for (final id in previous.difference(desired)) {
      await service.cancel(id);
    }
  }

  static int _minuteOf(String value) {
    final time = ReminderTime.parse(value);
    return time.hour * 60 + time.minute;
  }

  Future<void> _cancelManaged() async {
    final previous = await _readIds();
    for (final id in previous.where(NotificationPlanner.isManagedId)) {
      await service.cancel(id);
    }
    await _rememberIds({});
  }

  /// Watches the tables that affect reminders and syncs after a short debounce.
  /// This covers create, edit, complete, delete and planner changes from any
  /// screen without each widget remembering to reschedule notifications.
  StreamSubscription<void> watch() {
    Timer? timer;
    final updates = database.tableUpdates(
      TableUpdateQuery.onAllTables([
        database.tasks,
        database.scheduleBlocks,
        database.habits,
        database.habitEntries,
        database.userSettings,
      ]),
    );
    final subscription = updates.listen((_) {
      timer?.cancel();
      timer = Timer(const Duration(milliseconds: 500), () {
        // Failures are non-fatal: the next app start or background check
        // retries the sync.
        sync().catchError((_) {});
      });
    });
    sync().catchError((_) {});
    return subscription;
  }
}
