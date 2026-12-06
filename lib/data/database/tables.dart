import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';

/// Tasks the user creates. Dates are stored as local midnight for due dates so
/// "today" comparisons are exact.
///
/// Recurrence is stored on the series anchor. Generated occurrences point back
/// through [recurrenceSourceId], which (together with [dueDate]) is unique so a
/// sweep can never create the same occurrence twice.
@DataClassName('Task')
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get category => intEnum<TaskCategory>()();
  IntColumn get priority => intEnum<TaskPriority>()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Subtask parent. Deleting a parent cascades at the SQL level; the
  /// repository uses soft deletion so subtasks can be restored with it.
  IntColumn get parentTaskId => integer().nullable().references(
    Tasks,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get estimatedMinutes => integer().nullable()();

  IntColumn get recurrenceKind =>
      intEnum<RecurrenceKind>().withDefault(const Constant(0))();
  IntColumn get recurrenceInterval =>
      integer().withDefault(const Constant(1))();
  IntColumn get recurrenceWeekdays =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get recurrenceEndDate => dateTime().nullable()();
  IntColumn get recurrenceMode =>
      intEnum<RecurrenceMode>().withDefault(const Constant(0))();
  IntColumn get recurrenceSourceId => integer().nullable()();
  DateTimeColumn get recurrenceAnchorDate => dateTime().nullable()();

  /// Per-task reminder time on the due date, in minutes from midnight. -1
  /// disables the reminder. Stored as wall-clock minutes rather than an
  /// instant so a time-zone change keeps the intended local time.
  IntColumn get reminderMinutes => integer().withDefault(const Constant(-1))();
  BoolColumn get isRecurrenceOverride =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isSkipped => boolean().withDefault(const Constant(false))();

  /// Soft deletion keeps relationships intact until the record is purged or
  /// restored from Recently Deleted.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// A planned block in the daily timeline. Times are stored as minutes from
/// midnight so comparisons and overlap checks are integer-only and do not
/// depend on a time zone at read time.
@DataClassName('ScheduleBlock')
class ScheduleBlocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get startMinute => integer()();
  IntColumn get endMinute => integer()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  IntColumn get kind => intEnum<ScheduleKind>()();
  IntColumn get taskId => integer().nullable().references(
    Tasks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get note => text().withDefault(const Constant(''))();

  /// Minutes before the block starts to remind, or -1 for no reminder.
  IntColumn get reminderMinutes => integer().withDefault(const Constant(-1))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// One focus or break session. Elapsed time is stored plus the wall-clock
/// moment it was last resumed, so the remaining time survives an app restart
/// without a background countdown process.
@DataClassName('FocusSession')
class FocusSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get taskId => integer().nullable().references(
    Tasks,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get phase => intEnum<FocusPhase>()();
  IntColumn get status => intEnum<FocusStatus>()();
  IntColumn get plannedSeconds => integer()();
  IntColumn get elapsedSeconds => integer().withDefault(const Constant(0))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get lastResumedAt => dateTime().nullable()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get interruptions => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// One productivity record per calendar day.
@DataClassName('ProductivityRecord')
class ProductivityRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  RealColumn get usefulHours => real()();
  RealColumn get unproductiveHours => real()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {date},
  ];
}

/// One mood entry per calendar day.
@DataClassName('MoodRecord')
class MoodRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get mood => intEnum<MoodType>()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {date},
  ];
}

/// "Memorable Moment of the Day" journal, one entry per day.
@DataClassName('JournalEntry')
class JournalEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  TextColumn get bestMoment => text().withDefault(const Constant(''))();
  TextColumn get learned => text().withDefault(const Constant(''))();
  TextColumn get thoughts => text().withDefault(const Constant(''))();
  TextColumn get reflection => text().withDefault(const Constant(''))();
  TextColumn get gratitude => text().withDefault(const Constant(''))();
  TextColumn get dailyLearning => text().withDefault(const Constant(''))();
  IntColumn get energyLevel => integer().withDefault(const Constant(3))();
  TextColumn get guidedReflection => text().withDefault(const Constant(''))();

  /// Soft deletion keeps an entry recoverable from Recently Deleted for 30
  /// days. The unique date column means a deleted row is revived instead of
  /// duplicated when the user writes that day again.
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {date},
  ];
}

/// Target values a user sets for a given day and goal type.
@DataClassName('DailyGoal')
class DailyGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get type => intEnum<GoalType>()();
  RealColumn get targetHours => real()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {date, type},
  ];
}

/// One logged activity session against a [DailyGoals] row.
///
/// Progress is stored as individual sessions and the day total is the sum of
/// them, so several sessions accumulate instead of overwriting each other.
/// [sessionKey] is an idempotency key: retrying the same user action cannot
/// insert the session twice. Legacy rows predating the key keep a null value
/// and still count towards the total.
@DataClassName('GoalProgressEntry')
class GoalProgress extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId =>
      integer().references(DailyGoals, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get date => dateTime()();
  RealColumn get achievedHours => real()();
  TextColumn get sessionKey => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

/// Unlockable achievements. Rows are seeded on first open and `unlockedAt` is
/// written when the threshold is reached.
///
/// [metric] says which real counter the badge measures; [thresholdDays] holds
/// the threshold in that metric's unit (days, hours, sessions or entries).
@DataClassName('Achievement')
class Achievements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 40)();
  TextColumn get title => text()();
  TextColumn get description => text()();
  IntColumn get thresholdDays => integer()();
  IntColumn get metric =>
      intEnum<AchievementMetric>().withDefault(const Constant(0))();
  DateTimeColumn get unlockedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {code},
  ];
}

/// A habit the user wants to build. Weekdays and rest days are bitmasks
/// (Monday = bit 0, Sunday = bit 6) so a schedule is one integer.
///
/// Deletion is soft, like tasks: an accidental delete can be restored without
/// losing the completion history that makes streaks meaningful.
@DataClassName('Habit')
class Habits extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get scheduleKind =>
      intEnum<HabitScheduleKind>().withDefault(const Constant(0))();
  IntColumn get weekdays => integer().withDefault(const Constant(127))();

  /// Planned rest days never break a streak and never trigger a reminder.
  IntColumn get restWeekdays => integer().withDefault(const Constant(0))();
  IntColumn get kind => intEnum<HabitKind>().withDefault(const Constant(0))();
  RealColumn get targetValue => real().withDefault(const Constant(1))();
  TextColumn get unit => text().withDefault(const Constant(''))();
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Minutes from midnight, so the reminder survives time-zone changes as a
  /// wall-clock preference.
  IntColumn get reminderMinutes => integer().withDefault(const Constant(480))();
  DateTimeColumn get startDate => dateTime()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// One value per habit per day. Checkbox habits store 1; measurable habits
/// store the logged amount, and completion is `value >= target`.
@DataClassName('HabitEntry')
class HabitEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get habitId =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get date => dateTime()();
  RealColumn get value => real()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, date},
  ];
}

/// An explicit "rest / recovery" day for a habit. It is deliberately not a
/// completion: the day is excluded from the streak instead of being faked as
/// done, which is what "streak recovery without fabricating days" means here.
@DataClassName('HabitSkip')
class HabitSkips extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get habitId =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get date => dateTime()();
  TextColumn get reason => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, date},
  ];
}

/// A long-term goal. Numeric progress has exactly one source at a time and
/// milestones are checkpoints, so nothing is double counted.
@DataClassName('LongTermGoal')
class LongTermGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get category => intEnum<GoalCategory>()();
  DateTimeColumn get deadline => dateTime().nullable()();
  RealColumn get targetValue => real().withDefault(const Constant(0))();
  TextColumn get unit => text().withDefault(const Constant(''))();
  IntColumn get progressSource =>
      intEnum<GoalProgressSource>().withDefault(const Constant(0))();
  IntColumn get linkedHabitId => integer().nullable().references(
    Habits,
    #id,
    onDelete: KeyAction.setNull,
  )();
  RealColumn get manualProgress => real().withDefault(const Constant(0))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// A checkpoint inside a long-term goal.
@DataClassName('Milestone')
class Milestones extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId =>
      integer().references(LongTermGoals, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text().withLength(min: 1, max: 160)();
  DateTimeColumn get dueDate => dateTime().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// Single row (id = 1) holding profile and reminder preferences.
@DataClassName('UserSetting')
class UserSettings extends Table {
  IntColumn get id => integer()();
  TextColumn get username => text().withDefault(const Constant(''))();
  BoolColumn get onboardingDone =>
      boolean().withDefault(const Constant(false))();
  IntColumn get themeMode =>
      intEnum<ThemePreference>().withDefault(const Constant(2))();
  BoolColumn get taskReminders => boolean().withDefault(const Constant(true))();
  BoolColumn get journalReminder =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get moodReminder => boolean().withDefault(const Constant(true))();
  TextColumn get reminderTime => text().withDefault(const Constant('20:00'))();

  // Independent per-category notification schedules. Each category has its own
  // switch and time so completing one activity never silences another.
  BoolColumn get habitReminders =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get blockReminders =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get focusNotifications =>
      boolean().withDefault(const Constant(true))();
  TextColumn get taskReminderTime =>
      text().withDefault(const Constant('09:00'))();
  TextColumn get journalReminderTime =>
      text().withDefault(const Constant('20:00'))();
  TextColumn get moodReminderTime =>
      text().withDefault(const Constant('20:00'))();
  TextColumn get habitReminderTime =>
      text().withDefault(const Constant('08:00'))();

  // Focus timer preferences.
  IntColumn get focusMinutes => integer().withDefault(const Constant(25))();
  IntColumn get shortBreakMinutes => integer().withDefault(const Constant(5))();
  IntColumn get longBreakMinutes => integer().withDefault(const Constant(15))();
  IntColumn get longBreakEvery => integer().withDefault(const Constant(4))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class WeeklyReflections extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get weekStart => dateTime()();
  TextColumn get gratitude => text().withDefault(const Constant(''))();
  TextColumn get dailyLearning => text().withDefault(const Constant(''))();
  IntColumn get energyLevel => integer().withDefault(const Constant(3))();
  TextColumn get guidedReflection => text().withDefault(const Constant(''))();
  TextColumn get reflection => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {weekStart},
  ];
}
