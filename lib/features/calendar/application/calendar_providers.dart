import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/repositories/mood_repository.dart';
import '../../journal/application/journal_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../productivity/application/productivity_providers.dart';
import '../../tasks/application/task_providers.dart';

class CalendarDayData {
  const CalendarDayData({
    required this.date,
    required this.percentage,
    required this.tracked,
    required this.taskCount,
    required this.completedTaskCount,
    this.mood,
    this.journal,
  });

  final DateTime date;
  final double percentage;
  final bool tracked;
  final int taskCount;
  final int completedTaskCount;
  final MoodDay? mood;
  final JournalEntry? journal;

  bool get hasJournal => journal != null;
}

class CalendarMonthData {
  const CalendarMonthData({required this.month, required this.days});

  final DateTime month;
  final Map<DateTime, CalendarDayData> days;

  CalendarDayData? day(DateTime date) => days[AppDate.dateOnly(date)];
}

/// Joins productivity, mood, journal and task rows for a month.
final calendarMonthProvider =
    FutureProvider.family<CalendarMonthData, DateTime>((ref, month) async {
      final target = AppDate.startOfMonth(month);
      final percentages = await ref.watch(percentagesProvider.future);
      final moods = await ref.watch(moodDaysProvider.future);
      final journal = await ref.watch(journalEntriesProvider.future);
      final tasks = await ref.watch(taskListProvider(const TaskQuery()).future);

      final moodByDay = {
        for (final mood in moods) AppDate.dateOnly(mood.date): mood,
      };
      final journalByDay = {
        for (final entry in journal) AppDate.dateOnly(entry.date): entry,
      };

      final days = <DateTime, CalendarDayData>{};
      for (var day = 1; day <= AppDate.daysInMonth(target); day++) {
        final date = DateTime(target.year, target.month, day);
        final tasksForDay = tasks
            .where(
              (task) =>
                  task.dueDate != null &&
                  AppDate.isSameDay(task.dueDate!, date),
            )
            .toList();
        final percentage = percentages[date] ?? 0;
        days[date] = CalendarDayData(
          date: date,
          percentage: percentage,
          tracked: percentages.containsKey(date),
          taskCount: tasksForDay.length,
          completedTaskCount: tasksForDay
              .where((task) => task.isCompleted)
              .length,
          mood: moodByDay[date],
          journal: journalByDay[date],
        );
      }

      return CalendarMonthData(month: target, days: days);
    });

/// Month navigation state for the calendar screen.
class CalendarController extends Notifier<DateTime> {
  @override
  DateTime build() => AppDate.startOfMonth(DateTime.now());

  void nextMonth() => state = DateTime(state.year, state.month + 1);

  void previousMonth() => state = DateTime(state.year, state.month - 1);

  void goToMonth(DateTime month) => state = AppDate.startOfMonth(month);
}

final calendarControllerProvider =
    NotifierProvider<CalendarController, DateTime>(CalendarController.new);
