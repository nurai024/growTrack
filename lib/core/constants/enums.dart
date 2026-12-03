import 'package:flutter/material.dart';

/// Task categories. Stored as their index in the database, therefore the
/// declaration order must never change (append new values at the end).
enum TaskCategory {
  study(0, 'Study', Icons.menu_book_rounded),
  work(1, 'Work', Icons.work_rounded),
  sport(2, 'Sport', Icons.fitness_center_rounded),
  reading(3, 'Reading', Icons.auto_stories_rounded),
  personal(4, 'Personal', Icons.self_improvement_rounded),
  other(5, 'Other', Icons.category_rounded);

  const TaskCategory(this.dbValue, this.label, this.icon);

  final int dbValue;
  final String label;
  final IconData icon;

  static TaskCategory fromDb(int value) {
    for (final category in TaskCategory.values) {
      if (category.dbValue == value) return category;
    }
    return TaskCategory.other;
  }
}

/// Task priority. Index order is the natural sort order (low -> high).
enum TaskPriority {
  low(0, 'Low', Icons.arrow_downward_rounded),
  medium(1, 'Medium', Icons.remove_rounded),
  high(2, 'High', Icons.arrow_upward_rounded);

  const TaskPriority(this.dbValue, this.label, this.icon);

  final int dbValue;
  final String label;
  final IconData icon;

  static TaskPriority fromDb(int value) {
    for (final priority in TaskPriority.values) {
      if (priority.dbValue == value) return priority;
    }
    return TaskPriority.medium;
  }
}

/// Daily mood. Index order must stay stable.
enum MoodType {
  happy(0, 'Happy', '😀'),
  normal(1, 'Normal', '😐'),
  sad(2, 'Sad', '😢'),
  tired(3, 'Tired', '😴'),
  angry(4, 'Angry', '😡');

  const MoodType(this.dbValue, this.label, this.emoji);

  final int dbValue;
  final String label;
  final String emoji;

  static MoodType fromDb(int value) {
    for (final mood in MoodType.values) {
      if (mood.dbValue == value) return mood;
    }
    return MoodType.normal;
  }
}

/// Types of daily goals a user can set targets for.
enum GoalType {
  study(0, 'Study', Icons.menu_book_rounded),
  workout(1, 'Workout', Icons.fitness_center_rounded),
  reading(2, 'Reading', Icons.auto_stories_rounded),
  personal(3, 'Personal', Icons.self_improvement_rounded);

  const GoalType(this.dbValue, this.label, this.icon);

  final int dbValue;
  final String label;
  final IconData icon;

  static GoalType fromDb(int value) {
    for (final goal in GoalType.values) {
      if (goal.dbValue == value) return goal;
    }
    return GoalType.personal;
  }
}

/// How a task repeats. Stored by index; append new values at the end.
enum RecurrenceKind {
  none(0, 'Does not repeat'),
  daily(1, 'Daily'),
  weekly(2, 'Weekly'),
  monthly(3, 'Monthly'),
  custom(4, 'Custom');

  const RecurrenceKind(this.dbValue, this.label);

  final int dbValue;
  final String label;

  static RecurrenceKind fromDb(int value) {
    for (final kind in RecurrenceKind.values) {
      if (kind.dbValue == value) return kind;
    }
    return RecurrenceKind.none;
  }
}

/// Scheduled recurrences create future occurrences ahead of time. The
/// after-completion mode creates the next occurrence only when the current one
/// is completed.
enum RecurrenceMode {
  scheduled(0, 'On a schedule'),
  afterCompletion(1, 'After completion');

  const RecurrenceMode(this.dbValue, this.label);

  final int dbValue;
  final String label;

  static RecurrenceMode fromDb(int value) {
    for (final mode in RecurrenceMode.values) {
      if (mode.dbValue == value) return mode;
    }
    return RecurrenceMode.scheduled;
  }
}

/// Type of a planner time block.
enum ScheduleKind {
  task(0, 'Task', Icons.check_circle_outline_rounded),
  focus(1, 'Focus', Icons.center_focus_strong_rounded),
  rest(2, 'Break', Icons.local_cafe_rounded),
  personal(3, 'Personal', Icons.self_improvement_rounded),
  other(4, 'Other', Icons.schedule_rounded);

  const ScheduleKind(this.dbValue, this.label, this.icon);

  final int dbValue;
  final String label;
  final IconData icon;

  static ScheduleKind fromDb(int value) {
    for (final kind in ScheduleKind.values) {
      if (kind.dbValue == value) return kind;
    }
    return ScheduleKind.task;
  }
}

/// Lifecycle of a focus session row.
enum FocusStatus {
  running(0, 'Running'),
  paused(1, 'Paused'),
  completed(2, 'Completed'),
  cancelled(3, 'Cancelled');

  const FocusStatus(this.dbValue, this.label);

  final int dbValue;
  final String label;

  static FocusStatus fromDb(int value) {
    for (final status in FocusStatus.values) {
      if (status.dbValue == value) return status;
    }
    return FocusStatus.completed;
  }
}

/// Focus time versus recovery time. Both are stored so a session that is
/// interrupted by a restart can be restored in the right phase.
enum FocusPhase {
  focus(0, 'Focus'),
  shortBreak(1, 'Short break'),
  longBreak(2, 'Long break');

  const FocusPhase(this.dbValue, this.label);

  final int dbValue;
  final String label;

  bool get isBreak => this != FocusPhase.focus;

  static FocusPhase fromDb(int value) {
    for (final phase in FocusPhase.values) {
      if (phase.dbValue == value) return phase;
    }
    return FocusPhase.focus;
  }
}

/// How often a habit is expected. Stored by index; append new values only.
enum HabitScheduleKind {
  daily(0, 'Every day'),
  weekly(1, 'Weekly'),
  custom(2, 'Custom days');

  const HabitScheduleKind(this.dbValue, this.label);

  final int dbValue;
  final String label;

  static HabitScheduleKind fromDb(int value) {
    for (final kind in HabitScheduleKind.values) {
      if (kind.dbValue == value) return kind;
    }
    return HabitScheduleKind.daily;
  }
}

/// Checkbox habits are done or not; measurable habits accumulate a value
/// (minutes, pages, glasses) against a target.
enum HabitKind {
  checkbox(0, 'Check off', 'Done'),
  measurable(1, 'Track a number', 'Amount');

  const HabitKind(this.dbValue, this.label, this.inputLabel);

  final int dbValue;
  final String label;
  final String inputLabel;

  static HabitKind fromDb(int value) {
    for (final kind in HabitKind.values) {
      if (kind.dbValue == value) return kind;
    }
    return HabitKind.checkbox;
  }
}

/// Long-term goal categories. Stored by index.
enum GoalCategory {
  study(0, 'Study', Icons.menu_book_rounded),
  career(1, 'Career', Icons.work_rounded),
  health(2, 'Health', Icons.favorite_rounded),
  finance(3, 'Finance', Icons.savings_rounded),
  creative(4, 'Creative', Icons.palette_rounded),
  personal(5, 'Personal', Icons.self_improvement_rounded),
  other(6, 'Other', Icons.flag_rounded);

  const GoalCategory(this.dbValue, this.label, this.icon);

  final int dbValue;
  final String label;
  final IconData icon;

  static GoalCategory fromDb(int value) {
    for (final category in GoalCategory.values) {
      if (category.dbValue == value) return category;
    }
    return GoalCategory.other;
  }
}

/// Where a long-term goal's progress comes from.
///
/// Exactly one source is used at a time: tracked goals ignore the manual value
/// and manual goals ignore tracked activity, so the same work is never counted
/// twice. Milestones are checkpoints and never add to the numeric progress.
enum GoalProgressSource {
  manual(0, 'Manual progress', 'units'),
  completedTasks(1, 'Completed tasks', 'tasks'),
  habit(2, 'Habit check-ins', 'check-ins'),
  focusMinutes(3, 'Focus minutes', 'minutes');

  const GoalProgressSource(this.dbValue, this.label, this.defaultUnit);

  final int dbValue;
  final String label;
  final String defaultUnit;

  static GoalProgressSource fromDb(int value) {
    for (final source in GoalProgressSource.values) {
      if (source.dbValue == value) return source;
    }
    return GoalProgressSource.manual;
  }
}

/// What an achievement measures. Stored by index, so append new values only.
///
/// Every metric is computed from rows the user actually created; no metric is
/// estimated or inferred. `thresholdDays` on the achievement row holds the
/// threshold in this metric's unit.
enum AchievementMetric {
  productiveDays(0, 'productive days', 'Days at or above 60% useful time'),
  studyHours(1, 'study hours', 'Hours logged against Study goals'),
  readingHours(2, 'reading hours', 'Hours logged against Reading goals'),
  focusSessions(3, 'focus sessions', 'Completed focus sessions'),
  habitCheckins(4, 'habit check-ins', 'Completed habit days'),
  journalEntries(5, 'journal entries', 'Saved journal entries'),
  journalStreak(6, 'day journal streak', 'Back-to-back journal days');

  const AchievementMetric(this.dbValue, this.unit, this.description);

  final int dbValue;
  final String unit;
  final String description;

  /// Human label for the group a badge belongs to.
  String get group => switch (this) {
    AchievementMetric.productiveDays => 'Growth',
    AchievementMetric.studyHours || AchievementMetric.readingHours =>
      'Learning',
    AchievementMetric.focusSessions => 'Focus',
    AchievementMetric.habitCheckins => 'Habits',
    AchievementMetric.journalEntries || AchievementMetric.journalStreak =>
      'Reflection',
  };

  static AchievementMetric fromDb(int value) {
    for (final metric in AchievementMetric.values) {
      if (metric.dbValue == value) return metric;
    }
    return AchievementMetric.productiveDays;
  }
}

/// User selected theme mode. Persisted both in SharedPreferences and in the
/// settings table so the UI can react without an extra async lookup.
enum ThemePreference {
  system(0, 'System'),
  light(1, 'Light'),
  dark(2, 'Dark');

  const ThemePreference(this.dbValue, this.label);

  final int dbValue;
  final String label;

  ThemeMode get materialMode => switch (this) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };

  static ThemePreference fromDb(int value) {
    for (final pref in ThemePreference.values) {
      if (pref.dbValue == value) return pref;
    }
    return ThemePreference.dark;
  }
}
