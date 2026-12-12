import '../core/utils/app_date.dart';

/// The kinds of real record that can appear on the growth timeline.
enum GrowthEventKind {
  task('Task', 'Completed task'),
  journal('Reflection', 'Journal entry'),
  habit('Habit', 'Habit kept'),
  goal('Goal', 'Goal completed'),
  milestone('Milestone', 'Milestone reached'),
  focus('Focus', 'Focus session'),
  achievement('Achievement', 'Achievement unlocked');

  const GrowthEventKind(this.label, this.detail);

  final String label;
  final String detail;

  static GrowthEventKind fromKey(String key) {
    for (final kind in GrowthEventKind.values) {
      if (kind.name == key) return kind;
    }
    return GrowthEventKind.task;
  }
}

/// One real moment from the user's own data.
class GrowthEvent {
  const GrowthEvent({
    required this.kind,
    required this.title,
    required this.date,
    this.detail = '',
    this.value,
  });

  final GrowthEventKind kind;
  final String title;
  final DateTime date;
  final String detail;

  /// Raw numeric value: minutes for focus, habit value, or null.
  final double? value;

  DateTime get day => AppDate.dateOnly(date);
}

/// All timeline events plus the counts shown above the list.
///
/// Nothing here is demonstration data: every event comes from a stored task,
/// journal, habit, goal, milestone, focus session or achievement row.
class GrowthTimeline {
  const GrowthTimeline({required this.events});

  final List<GrowthEvent> events;

  bool get isEmpty => events.isEmpty;

  int get totalMoments => events.length;

  int get activeDays => {for (final event in events) event.day}.length;

  int get thisMonth {
    final now = DateTime.now();
    return events.where((event) => AppDate.isSameMonth(event.day, now)).length;
  }

  int get completedTasks => _count(GrowthEventKind.task);

  int get reflections => _count(GrowthEventKind.journal);

  int get habitDays => _count(GrowthEventKind.habit);

  int _count(GrowthEventKind kind) =>
      events.where((event) => event.kind == kind).length;
}
