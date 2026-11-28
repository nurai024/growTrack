/// Independent reminder categories. Each one is enabled, timed and deduplicated
/// on its own so one completed activity never silences an unrelated reminder.
enum ReminderCategory { tasks, journal, mood }

/// Parsed "HH:mm" reminder time. Kept free of Flutter types so the policy can be
/// unit tested without a widget binding.
class ReminderTime {
  const ReminderTime(this.hour, this.minute);

  static const ReminderTime fallback = ReminderTime(20, 0);

  final int hour;
  final int minute;

  /// Parses `HH:mm`. Invalid or out-of-range values fall back to 20:00 rather
  /// than crashing the background isolate.
  static ReminderTime parse(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return fallback;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return fallback;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return fallback;
    return ReminderTime(hour, minute);
  }

  /// The moment this reminder becomes due on the given day, in local time.
  DateTime dueOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);
}

/// What, if anything, should be posted right now.
class ReminderDecision {
  const ReminderDecision._({
    this.category,
    this.title,
    this.body,
    required this.reason,
  });

  final ReminderCategory? category;
  final String? title;
  final String? body;

  /// Short machine-readable explanation used by tests and logs.
  final String reason;

  bool get shouldSend => category != null;
}

/// Decides whether a daily reminder is due.
///
/// The background job wakes up on a coarse schedule, so the policy (not the
/// scheduler) is responsible for respecting the chosen time and for sending at
/// most one notification per category per calendar day. Activities the user
/// already completed are never nagged about.
abstract final class ReminderPolicy {
  /// Default time used when the stored preference is empty or invalid.
  static const String defaultTime = '20:00';

  static ReminderDecision decide({
    required DateTime now,
    required String reminderTime,
    required bool tasksEnabled,
    required bool journalEnabled,
    required bool moodEnabled,
    required int openTasksDueSoon,
    required bool journalLogged,
    required bool moodLogged,
    required Set<ReminderCategory> sentToday,
  }) {
    final due = ReminderTime.parse(reminderTime).dueOn(now);
    if (now.isBefore(due)) {
      return const ReminderDecision._(reason: 'before_time');
    }

    if (tasksEnabled &&
        openTasksDueSoon > 0 &&
        !sentToday.contains(ReminderCategory.tasks)) {
      return ReminderDecision._(
        category: ReminderCategory.tasks,
        title: "Today's focus",
        body: openTasksDueSoon == 1
            ? 'One task is waiting for you. A small step still counts.'
            : '$openTasksDueSoon tasks are due soon. Pick the one that matters '
                  'most and start there.',
        reason: 'task_reminder',
      );
    }

    if (journalEnabled &&
        !journalLogged &&
        !sentToday.contains(ReminderCategory.journal)) {
      return const ReminderDecision._(
        category: ReminderCategory.journal,
        title: 'A moment worth keeping',
        body: 'Take two minutes to capture what you learned today.',
        reason: 'journal_reminder',
      );
    }

    if (moodEnabled &&
        !moodLogged &&
        !sentToday.contains(ReminderCategory.mood)) {
      return const ReminderDecision._(
        category: ReminderCategory.mood,
        title: 'How are you feeling?',
        body: 'A quick mood check-in keeps your trends meaningful.',
        reason: 'mood_reminder',
      );
    }

    if (sentToday.isNotEmpty) {
      return const ReminderDecision._(reason: 'already_sent');
    }
    if (!tasksEnabled && !journalEnabled && !moodEnabled) {
      return const ReminderDecision._(reason: 'all_disabled');
    }
    return const ReminderDecision._(reason: 'nothing_to_remind');
  }
}
