/// An item waiting in Recently Deleted.
///
/// Every entry carries the moment it was deleted so the UI can show the
/// remaining days before the 30-day cleanup removes it permanently.
enum TrashCategory { task, habit, journal, goal, milestone }

extension TrashCategoryLabel on TrashCategory {
  String get label => switch (this) {
    TrashCategory.task => 'Task',
    TrashCategory.habit => 'Habit',
    TrashCategory.journal => 'Journal',
    TrashCategory.goal => 'Goal',
    TrashCategory.milestone => 'Milestone',
  };

  String get retentionLabel => 'Removed';
}

class TrashEntry {
  const TrashEntry({
    required this.category,
    required this.id,
    required this.title,
    required this.deletedAt,
    this.subtitle = '',
  });

  final TrashCategory category;
  final int id;
  final String title;
  final String subtitle;
  final DateTime deletedAt;

  /// The day automatic cleanup will permanently remove this entry.
  DateTime get expiresAt => deletedAt.add(TrashRetention.window);

  int get daysRemaining {
    final remaining = expiresAt.difference(DateTime.now()).inDays;
    return remaining < 0 ? 0 : remaining;
  }
}

abstract final class TrashRetention {
  static const Duration window = Duration(days: 30);
}
