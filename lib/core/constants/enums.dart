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
