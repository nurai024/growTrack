import 'package:timezone/timezone.dart' as tz;

/// Notification groups. Each group has its own channel, icon and switch.
enum NotificationGroup { tasks, blocks, habits, journal, mood, focus }

/// One notification the app would like Android to deliver.
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.group,
    required this.title,
    required this.body,
    required this.when,
    this.repeatDaily = false,
    this.repeatWeekly = false,
  });

  final int id;
  final NotificationGroup group;
  final String title;
  final String body;
  final tz.TZDateTime when;

  /// Daily reminders repeat at the same wall-clock time; weekly habit
  /// reminders repeat on the scheduled weekday. Both are handled by the OS, so
  /// no background job is needed for delivery.
  final bool repeatDaily;
  final bool repeatWeekly;
}

class TaskReminderInput {
  const TaskReminderInput({
    required this.id,
    required this.title,
    required this.dueDate,
    required this.minuteOfDay,
  });

  final int id;
  final String title;
  final DateTime dueDate;

  /// Minutes from midnight on the due date.
  final int minuteOfDay;
}

class BlockReminderInput {
  const BlockReminderInput({
    required this.id,
    required this.title,
    required this.date,
    required this.startMinute,
    required this.reminderMinutes,
  });

  final int id;
  final String title;
  final DateTime date;
  final int startMinute;
  final int reminderMinutes;
}

class HabitReminderInput {
  const HabitReminderInput({
    required this.id,
    required this.title,
    required this.weekdays,
    required this.restWeekdays,
    required this.minuteOfDay,
    required this.startDate,
  });

  final int id;
  final String title;
  final int weekdays;
  final int restWeekdays;
  final int minuteOfDay;
  final DateTime startDate;
}

class ReminderSettings {
  const ReminderSettings({
    required this.tasksEnabled,
    required this.journalEnabled,
    required this.moodEnabled,
    required this.habitsEnabled,
    required this.blocksEnabled,
    required this.taskMinute,
    required this.journalMinute,
    required this.moodMinute,
    required this.habitMinute,
    this.journalLoggedToday = false,
    this.moodLoggedToday = false,
    this.openTasksDueSoon = 0,
    this.habitsDueToday = 0,
  });

  final bool tasksEnabled;
  final bool journalEnabled;
  final bool moodEnabled;
  final bool habitsEnabled;
  final bool blocksEnabled;
  final int taskMinute;
  final int journalMinute;
  final int moodMinute;
  final int habitMinute;
  final bool journalLoggedToday;
  final bool moodLoggedToday;
  final int openTasksDueSoon;
  final int habitsDueToday;
}

/// Builds the full set of notifications for the next delivery window.
///
/// This class is pure: it takes rows and settings and returns a plan. That
/// makes DST, duplicate suppression and cancellation boundaries testable
/// without an Android device.
abstract final class NotificationPlanner {
  static const int taskIdBase = 10000;
  static const int blockIdBase = 20000;
  static const int habitIdBase = 30000;
  static const int categoryTaskDigest = 2001;
  static const int categoryJournal = 2002;
  static const int categoryMood = 2003;
  static const int categoryHabitDigest = 2004;
  static const int focusId = 40001;

  static int taskNotificationId(int taskId) => taskIdBase + taskId;
  static int blockNotificationId(int blockId) => blockIdBase + blockId;
  static int habitNotificationId(int habitId, int weekday) =>
      habitIdBase + habitId * 8 + weekday;

  /// All ids this planner can own, used to cancel stale notifications.
  static bool isManagedId(int id) =>
      (id >= taskIdBase && id < blockIdBase) ||
      (id >= blockIdBase && id < habitIdBase) ||
      (id >= habitIdBase && id < 40000) ||
      id == focusId ||
      (id >= categoryTaskDigest && id <= categoryHabitDigest);

  /// Next occurrence of a wall-clock time, today if still ahead, otherwise
  /// tomorrow. Constructed in [location] so daylight-saving transitions use
  /// the local wall time instead of a fixed UTC offset.
  static tz.TZDateTime nextAt(
    tz.Location location,
    DateTime now,
    int minuteOfDay,
  ) {
    final localNow = tz.TZDateTime.from(now, location);
    final hour = (minuteOfDay ~/ 60).clamp(0, 23);
    final minute = (minuteOfDay % 60).clamp(0, 59);
    var candidate = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );
    if (!candidate.isAfter(localNow)) {
      candidate = tz.TZDateTime(
        location,
        localNow.year,
        localNow.month,
        localNow.day + 1,
        hour,
        minute,
      );
    }
    return candidate;
  }

  /// The first occurrence of [weekdays] at [minuteOfDay] that is still ahead.
  static tz.TZDateTime nextOnWeekday(
    tz.Location location,
    DateTime now,
    int weekday,
    int minuteOfDay,
  ) {
    final localNow = tz.TZDateTime.from(now, location);
    final hour = (minuteOfDay ~/ 60).clamp(0, 23);
    final minute = (minuteOfDay % 60).clamp(0, 59);
    var candidate = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );
    while (candidate.weekday != weekday || !candidate.isAfter(localNow)) {
      candidate = tz.TZDateTime(
        location,
        candidate.year,
        candidate.month,
        candidate.day + 1,
        hour,
        minute,
      );
    }
    return candidate;
  }

  static List<PlannedNotification> build({
    required tz.Location location,
    required DateTime now,
    required ReminderSettings settings,
    required List<TaskReminderInput> tasks,
    required List<BlockReminderInput> blocks,
    required List<HabitReminderInput> habits,
  }) {
    final localNow = tz.TZDateTime.from(now, location);
    final plan = <PlannedNotification>[];
    final seenIds = <int>{};

    void add(PlannedNotification notification) {
      if (seenIds.add(notification.id)) plan.add(notification);
    }

    if (settings.tasksEnabled) {
      for (final task in tasks) {
        if (task.minuteOfDay < 0) continue;
        final when = tz.TZDateTime(
          location,
          task.dueDate.year,
          task.dueDate.month,
          task.dueDate.day,
          task.minuteOfDay ~/ 60,
          task.minuteOfDay % 60,
        );
        if (!when.isAfter(localNow)) continue;
        add(
          PlannedNotification(
            id: taskNotificationId(task.id),
            group: NotificationGroup.tasks,
            title: 'Task reminder',
            body: task.title,
            when: when,
          ),
        );
      }
      if (settings.openTasksDueSoon > 0) {
        add(
          PlannedNotification(
            id: categoryTaskDigest,
            group: NotificationGroup.tasks,
            title: "Today's focus",
            body: settings.openTasksDueSoon == 1
                ? 'One task is waiting for you. A small step still counts.'
                : '${settings.openTasksDueSoon} tasks are due soon. Start with '
                      'the one that matters most.',
            when: nextAt(location, now, settings.taskMinute),
            repeatDaily: true,
          ),
        );
      }
    }

    if (settings.journalEnabled && !settings.journalLoggedToday) {
      add(
        PlannedNotification(
          id: categoryJournal,
          group: NotificationGroup.journal,
          title: 'A moment worth keeping',
          body: 'Take two minutes to capture what you learned today.',
          when: nextAt(location, now, settings.journalMinute),
          repeatDaily: true,
        ),
      );
    }

    if (settings.moodEnabled && !settings.moodLoggedToday) {
      add(
        PlannedNotification(
          id: categoryMood,
          group: NotificationGroup.mood,
          title: 'How are you feeling?',
          body: 'A quick mood check-in keeps your trends meaningful.',
          when: nextAt(location, now, settings.moodMinute),
          repeatDaily: true,
        ),
      );
    }

    if (settings.blocksEnabled) {
      for (final block in blocks) {
        if (block.reminderMinutes < 0) continue;
        final start = DateTime(
          block.date.year,
          block.date.month,
          block.date.day,
        ).add(Duration(minutes: block.startMinute - block.reminderMinutes));
        // Block dates are wall-clock values in the device time zone, the same
        // as every other reminder. Building the TZDateTime from components
        // keeps the alert on the clock the user picked across DST and when the
        // machine's own zone differs from the notification location.
        final when = tz.TZDateTime(
          location,
          start.year,
          start.month,
          start.day,
          start.hour,
          start.minute,
        );
        if (!when.isAfter(localNow)) continue;
        add(
          PlannedNotification(
            id: blockNotificationId(block.id),
            group: NotificationGroup.blocks,
            title: block.reminderMinutes == 0
                ? 'Starting now: ${block.title}'
                : 'Coming up: ${block.title}',
            body: block.reminderMinutes == 0
                ? 'Your planned block starts now.'
                : 'Starts in ${block.reminderMinutes} minutes.',
            when: when,
          ),
        );
      }
    }

    for (final habit in habits) {
      for (var weekday = 1; weekday <= 7; weekday++) {
        final bit = 1 << (weekday - 1);
        if (habit.weekdays & bit == 0) continue;
        if (habit.restWeekdays & bit != 0) continue;
        final when = nextOnWeekday(location, now, weekday, habit.minuteOfDay);
        if (when.isBefore(tz.TZDateTime.from(habit.startDate, location))) {
          continue;
        }
        add(
          PlannedNotification(
            id: habitNotificationId(habit.id, weekday),
            group: NotificationGroup.habits,
            title: habit.title,
            body: 'A small check-in keeps the streak honest.',
            when: when,
            repeatWeekly: true,
          ),
        );
      }
    }

    if (settings.habitsEnabled && settings.habitsDueToday > 0) {
      add(
        PlannedNotification(
          id: categoryHabitDigest,
          group: NotificationGroup.habits,
          title: 'Habit check-in',
          body: settings.habitsDueToday == 1
              ? 'One habit is still open today.'
              : '${settings.habitsDueToday} habits are still open today.',
          when: nextAt(location, now, settings.habitMinute),
          repeatDaily: true,
        ),
      );
    }

    plan.sort((a, b) => a.when.compareTo(b.when));
    return plan;
  }
}
