/// One match returned by global search, already shaped for the UI.
///
/// The category drives the group heading and the navigation target; the search
/// query itself never leaves the local SQLite database.
enum SearchCategory { task, subtask, journal, habit, goal, milestone }

extension SearchCategoryLabel on SearchCategory {
  String get label => switch (this) {
    SearchCategory.task => 'Tasks',
    SearchCategory.subtask => 'Subtasks',
    SearchCategory.journal => 'Journal',
    SearchCategory.habit => 'Habits',
    SearchCategory.goal => 'Goals',
    SearchCategory.milestone => 'Milestones',
  };
}

class SearchHit {
  const SearchHit({
    required this.category,
    required this.id,
    required this.title,
    this.snippet = '',
    this.date,
    this.parentId,
    this.context = '',
  });

  final SearchCategory category;
  final int id;
  final String title;
  final String snippet;
  final DateTime? date;

  /// Parent task for a subtask, parent goal for a milestone.
  final int? parentId;

  /// Human-readable location, for example the parent task or goal name.
  final String context;
}

/// Grouped results in stable presentation order.
class SearchResults {
  const SearchResults({required this.query, required this.hits});

  final String query;
  final List<SearchHit> hits;

  bool get isEmpty => hits.isEmpty;

  int get total => hits.length;

  Map<SearchCategory, List<SearchHit>> get grouped {
    final groups = <SearchCategory, List<SearchHit>>{};
    for (final hit in hits) {
      groups.putIfAbsent(hit.category, () => []).add(hit);
    }
    return groups;
  }
}
