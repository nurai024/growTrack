import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';

/// Tasks the user creates. Dates are stored as local midnight for due dates so
/// "today" comparisons are exact.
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
@DataClassName('Achievement')
class Achievements extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 40)();
  TextColumn get title => text()();
  TextColumn get description => text()();
  IntColumn get thresholdDays => integer()();
  DateTimeColumn get unlockedAt => dateTime().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {code},
  ];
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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
