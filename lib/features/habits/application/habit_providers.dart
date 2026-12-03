import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/habit_repository.dart';
import '../../../domain/habit_stats.dart';

/// Everything a habit card needs, derived from stored rows and today's date.
class HabitCardData {
  const HabitCardData({
    required this.habit,
    required this.stats,
    required this.todayStatus,
    required this.todayValue,
    required this.completedDays,
    required this.restDays,
  });

  final Habit habit;
  final HabitStats stats;
  final HabitDayStatus todayStatus;
  final double todayValue;
  final Set<DateTime> completedDays;
  final Set<DateTime> restDays;

  bool get doneToday => todayStatus == HabitDayStatus.done;

  double get target => habit.targetValue <= 0 ? 1 : habit.targetValue;

  double get todayRatio => (todayValue / target).clamp(0, 1).toDouble();
}

final habitRepositoryInstanceProvider = Provider<HabitRepository>(
  (ref) => ref.watch(habitRepositoryProvider),
);

final habitLibraryProvider = StreamProvider<List<HabitHistory>>(
  (ref) => ref.watch(habitRepositoryProvider).watchLibrary(),
);

final habitCardsProvider = Provider<AsyncValue<List<HabitCardData>>>((ref) {
  final today = ref.watch(todayProvider);
  final library = ref.watch(habitLibraryProvider);
  return library.whenData(
    (items) => [for (final item in items) _cardFor(item, today)],
  );
});

HabitCardData _cardFor(HabitHistory item, DateTime today) {
  final habit = item.habit;
  final target = habit.targetValue <= 0 ? 1.0 : habit.targetValue;
  final completed = <DateTime>{
    for (final entry in item.entries)
      if (HabitStatsCalculator.isComplete(entry.value, target))
        DateTime(entry.date.year, entry.date.month, entry.date.day),
  };
  final partial = <DateTime>{
    for (final entry in item.entries)
      if (entry.value > 0 &&
          !HabitStatsCalculator.isComplete(entry.value, target))
        DateTime(entry.date.year, entry.date.month, entry.date.day),
  };
  final rest = HabitStatsCalculator.datesOf([
    for (final skip in item.skips) skip.date,
  ]);
  final entryToday = item.entries
      .where(
        (entry) =>
            entry.date.year == today.year &&
            entry.date.month == today.month &&
            entry.date.day == today.day,
      )
      .firstOrNull;
  return HabitCardData(
    habit: habit,
    stats: HabitStatsCalculator.compute(
      completedDays: completed,
      partialDays: partial,
      restDays: rest,
      weekdays: habit.weekdays,
      restWeekdays: habit.restWeekdays,
      today: today,
      startDate: habit.startDate,
    ),
    todayStatus: HabitStatsCalculator.statusFor(
      day: today,
      today: today,
      weekdays: habit.weekdays,
      restWeekdays: habit.restWeekdays,
      completedDays: completed,
      restDays: rest,
      partialDays: partial,
    ),
    todayValue: entryToday?.value ?? 0,
    completedDays: completed,
    restDays: rest,
  );
}

final habitDetailProvider = StreamProvider.family<Habit?, int>(
  (ref, id) => ref.watch(habitRepositoryProvider).watchHabit(id),
);

final habitEntriesProvider = StreamProvider.family<List<HabitEntry>, int>(
  (ref, id) => ref.watch(habitRepositoryProvider).watchEntries(id),
);

final habitSkipsProvider = StreamProvider.family<List<HabitSkip>, int>(
  (ref, id) => ref.watch(habitRepositoryProvider).watchSkips(id),
);

final archivedHabitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitRepositoryProvider).watchArchived(),
);

final deletedHabitsProvider = StreamProvider<List<Habit>>(
  (ref) => ref.watch(habitRepositoryProvider).watchDeleted(),
);

/// Habit mutations with a single busy/error/message channel, matching the
/// other feature controllers.
class HabitActionState {
  const HabitActionState({this.busy = false, this.error, this.message});

  final bool busy;
  final String? error;
  final String? message;

  HabitActionState copyWith({
    bool? busy,
    String? error,
    bool clearError = false,
    String? message,
    bool clearMessage = false,
  }) => HabitActionState(
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
    message: clearMessage ? null : (message ?? this.message),
  );
}

class HabitActionController extends Notifier<HabitActionState> {
  @override
  HabitActionState build() => const HabitActionState();

  HabitRepository get _repository => ref.read(habitRepositoryProvider);

  Future<int?> create({
    required String title,
    required String note,
    required HabitScheduleKind scheduleKind,
    required int weekdays,
    required int restWeekdays,
    required HabitKind kind,
    required double targetValue,
    required String unit,
    required bool reminderEnabled,
    required int reminderMinutes,
  }) async {
    state = const HabitActionState(busy: true);
    try {
      final id = await _repository.createHabit(
        title: title,
        note: note,
        scheduleKind: scheduleKind,
        weekdays: weekdays,
        restWeekdays: restWeekdays,
        kind: kind,
        targetValue: targetValue,
        unit: unit,
        reminderEnabled: reminderEnabled,
        reminderMinutes: reminderMinutes,
      );
      state = const HabitActionState(message: 'Habit created');
      return id;
    } on AppException catch (error) {
      state = HabitActionState(error: error.message);
      return null;
    }
  }

  Future<bool> update({
    required int id,
    required String title,
    required String note,
    required HabitScheduleKind scheduleKind,
    required int weekdays,
    required int restWeekdays,
    required HabitKind kind,
    required double targetValue,
    required String unit,
    required bool reminderEnabled,
    required int reminderMinutes,
  }) async {
    state = const HabitActionState(busy: true);
    try {
      await _repository.updateHabit(
        id: id,
        title: title,
        note: note,
        scheduleKind: scheduleKind,
        weekdays: weekdays,
        restWeekdays: restWeekdays,
        kind: kind,
        targetValue: targetValue,
        unit: unit,
        reminderEnabled: reminderEnabled,
        reminderMinutes: reminderMinutes,
      );
      state = const HabitActionState(message: 'Habit updated');
      return true;
    } on AppException catch (error) {
      state = HabitActionState(error: error.message);
      return false;
    }
  }

  Future<void> toggle(int id, DateTime day) =>
      _run(() => _repository.toggleCheckbox(id, day), 'Habit updated');

  Future<void> logValue(int id, DateTime day, double value) => _run(
    () => _repository.setValue(id, day, value),
    value <= 0 ? 'Entry cleared' : 'Progress saved',
  );

  Future<void> addValue(int id, DateTime day, double delta) =>
      _run(() => _repository.addValue(id, day, delta), 'Progress saved');

  Future<void> markRest(int id, DateTime day) =>
      _run(() => _repository.markRestDay(id, day), 'Saved as a rest day');

  Future<void> clearRest(int id, DateTime day) =>
      _run(() => _repository.clearRestDay(id, day), 'Rest day removed');

  Future<void> archive(int id, {required bool archived}) => _run(
    () => _repository.setArchived(id, archived),
    archived ? 'Habit archived' : 'Habit restored',
  );

  Future<void> delete(int id) => _run(
    () => _repository.deleteHabit(id),
    'Habit moved to Recently Deleted',
  );

  Future<void> restore(int id) =>
      _run(() => _repository.restoreHabit(id), 'Habit restored');

  Future<void> _run(Future<void> Function() action, String success) async {
    if (state.busy) return;
    state = const HabitActionState(busy: true);
    try {
      await action();
      state = HabitActionState(message: success);
    } on AppException catch (error) {
      state = HabitActionState(error: error.message);
    }
  }

  void clearFeedback() => state = const HabitActionState();
}

final habitActionProvider =
    NotifierProvider<HabitActionController, HabitActionState>(
      HabitActionController.new,
    );
