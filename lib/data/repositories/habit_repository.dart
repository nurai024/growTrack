import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/app_date.dart';
import '../database/app_database.dart';
import '../database/daos/habit_dao.dart';

export '../database/daos/habit_dao.dart' show HabitHistory;

/// Habit persistence and validation. Streak maths lives in
/// `domain/habit_stats.dart` so it is pure and testable.
class HabitRepository {
  HabitRepository(this._dao);

  final HabitDao _dao;

  Stream<List<HabitHistory>> watchLibrary() => _dao.watchLibrary();

  Stream<Habit?> watchHabit(int id) => _dao.watchHabit(id);

  Stream<List<HabitEntry>> watchEntries(int habitId) =>
      _dao.watchEntriesFor(habitId);

  Stream<List<HabitSkip>> watchSkips(int habitId) =>
      _dao.watchSkipsFor(habitId);

  Stream<List<Habit>> watchArchived() => _dao.watchArchivedHabits();

  Stream<List<Habit>> watchDeleted() => _dao.watchDeletedHabits();

  Future<Habit?> findById(int id) => _dao.findHabit(id);

  /// All-time completed check-ins, used by achievement milestones.
  Future<int> totalCompletedEntries() => _dao.completedEntryCount();

  Future<int> createHabit({
    required String title,
    String note = '',
    required HabitScheduleKind scheduleKind,
    required int weekdays,
    int restWeekdays = 0,
    required HabitKind kind,
    double targetValue = 1,
    String unit = '',
    bool reminderEnabled = false,
    int reminderMinutes = 480,
    DateTime? startDate,
  }) {
    final cleanTitle = _validTitle(title);
    _validateSchedule(scheduleKind, weekdays, restWeekdays);
    _validateKind(kind, targetValue, unit);
    _validateReminder(reminderEnabled, reminderMinutes);
    final now = DateTime.now();
    return _dao.createHabit(
      HabitsCompanion.insert(
        title: cleanTitle,
        note: Value(note.trim()),
        scheduleKind: Value(scheduleKind),
        weekdays: Value(weekdays),
        restWeekdays: Value(restWeekdays),
        kind: Value(kind),
        targetValue: Value(targetValue),
        unit: Value(unit.trim()),
        reminderEnabled: Value(reminderEnabled),
        reminderMinutes: Value(reminderMinutes),
        startDate: AppDate.dateOnly(startDate ?? now),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> updateHabit({
    required int id,
    required String title,
    String note = '',
    required HabitScheduleKind scheduleKind,
    required int weekdays,
    int restWeekdays = 0,
    required HabitKind kind,
    double targetValue = 1,
    String unit = '',
    bool reminderEnabled = false,
    int reminderMinutes = 480,
  }) async {
    final cleanTitle = _validTitle(title);
    _validateSchedule(scheduleKind, weekdays, restWeekdays);
    _validateKind(kind, targetValue, unit);
    _validateReminder(reminderEnabled, reminderMinutes);
    final updated = await _dao.updateHabit(
      HabitsCompanion(
        id: Value(id),
        title: Value(cleanTitle),
        note: Value(note.trim()),
        scheduleKind: Value(scheduleKind),
        weekdays: Value(weekdays),
        restWeekdays: Value(restWeekdays),
        kind: Value(kind),
        targetValue: Value(targetValue),
        unit: Value(unit.trim()),
        reminderEnabled: Value(reminderEnabled),
        reminderMinutes: Value(reminderMinutes),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (!updated) throw const NotFoundException('That habit no longer exists.');
  }

  Future<void> setArchived(int id, bool archived) =>
      _dao.setArchived(id, archived);

  Future<void> deleteHabit(int id) => _dao.softDelete(id);

  Future<void> restoreHabit(int id) => _dao.restore(id);

  /// Toggles a checkbox habit for a day. Logging a future day is rejected: the
  /// stats only ever reflect days that actually happened.
  Future<void> toggleCheckbox(int habitId, DateTime day) async {
    final habit = await _requireHabit(habitId);
    _rejectFuture(day);
    final date = AppDate.dateOnly(day);
    final entry = await _dao.entryOn(habitId, date);
    final target = habit.targetValue <= 0 ? 1.0 : habit.targetValue;
    final done = entry != null && entry.value >= target;
    await _dao.setEntry(habitId: habitId, day: date, value: done ? 0 : target);
  }

  /// Sets a measurable habit's value for a day. The value replaces the previous
  /// one, so retries and edits cannot stack.
  Future<void> setValue(
    int habitId,
    DateTime day,
    double value, {
    String note = '',
  }) async {
    await _requireHabit(habitId);
    _rejectFuture(day);
    if (value.isNaN || value.isInfinite || value < 0 || value > 100000) {
      throw const ValidationException('Enter a value between 0 and 100000.');
    }
    await _dao.setEntry(
      habitId: habitId,
      day: AppDate.dateOnly(day),
      value: value,
      note: note.trim(),
    );
  }

  Future<void> addValue(int habitId, DateTime day, double delta) async {
    await _requireHabit(habitId);
    _rejectFuture(day);
    if (delta.isNaN || delta.isInfinite || delta == 0) return;
    await _dao.addEntryValue(
      habitId: habitId,
      day: AppDate.dateOnly(day),
      delta: delta,
    );
  }

  /// Marks a day as rest/recovery. It is excluded from the streak and never
  /// counted as a completion, so recovery stays honest.
  Future<void> markRestDay(
    int habitId,
    DateTime day, {
    String reason = '',
  }) async {
    await _requireHabit(habitId);
    _rejectFuture(day);
    await _dao.setRestDay(
      habitId: habitId,
      day: AppDate.dateOnly(day),
      reason: reason.trim(),
    );
  }

  Future<void> clearRestDay(int habitId, DateTime day) =>
      _dao.clearRestDay(habitId, AppDate.dateOnly(day));

  Future<Habit> _requireHabit(int id) async {
    final habit = await _dao.findHabit(id);
    if (habit == null) {
      throw const NotFoundException('That habit no longer exists.');
    }
    return habit;
  }

  static void _rejectFuture(DateTime day) {
    if (AppDate.dateOnly(day).isAfter(AppDate.today())) {
      throw const ValidationException('You cannot log a future day.');
    }
  }

  static String _validTitle(String title) {
    final clean = title.trim();
    if (clean.isEmpty) {
      throw const ValidationException('Give the habit a name.');
    }
    if (clean.length > 120) {
      throw const ValidationException('Keep the name under 120 characters.');
    }
    return clean;
  }

  static void _validateSchedule(
    HabitScheduleKind kind,
    int weekdays,
    int restWeekdays,
  ) {
    if (weekdays <= 0 || weekdays > 127) {
      throw const ValidationException('Choose at least one day.');
    }
    if (restWeekdays < 0 || restWeekdays > 127) {
      throw const ValidationException('Choose valid rest days.');
    }
    if (restWeekdays & ~weekdays != 0) {
      throw const ValidationException(
        'Rest days must be days the habit is scheduled.',
      );
    }
  }

  static void _validateKind(HabitKind kind, double target, String unit) {
    if (kind == HabitKind.measurable) {
      if (target.isNaN || target.isInfinite || target <= 0 || target > 100000) {
        throw const ValidationException('Set a target above zero.');
      }
      if (unit.trim().length > 16) {
        throw const ValidationException('Keep the unit under 16 characters.');
      }
    }
  }

  static void _validateReminder(bool enabled, int minutes) {
    if (!enabled) return;
    if (minutes < 0 || minutes > 1439) {
      throw const ValidationException('Choose a valid reminder time.');
    }
  }
}
