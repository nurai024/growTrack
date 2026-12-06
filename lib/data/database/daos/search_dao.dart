import 'package:drift/drift.dart';

import '../../../domain/search.dart';
import '../app_database.dart';
import '../tables.dart';

part 'search_dao.g.dart';

/// Read-only search across every user-authored text field. Queries stay on the
/// device and are plain `LIKE` scans, which is fast for a personal tracker and
/// needs no extra search service or index.
@DriftAccessor(
  tables: [Tasks, JournalEntries, Habits, LongTermGoals, Milestones],
)
class SearchDao extends DatabaseAccessor<AppDatabase> with _$SearchDaoMixin {
  SearchDao(super.db);

  /// Maximum matches per category, so one noisy category cannot bury the rest.
  static const int limitPerCategory = 25;

  Future<List<SearchHit>> search(String rawQuery) async {
    final term = rawQuery.trim();
    if (term.isEmpty) return const [];
    final pattern = _pattern(term);
    final results = <SearchHit>[];

    results.addAll(await _searchTasks(pattern));
    results.addAll(await _searchJournal(pattern));
    results.addAll(await _searchHabits(pattern));
    results.addAll(await _searchGoals(pattern));
    results.addAll(await _searchMilestones(pattern));

    // Stable group order (tasks first, milestones last), newest first inside a
    // group so the most relevant recent item is easiest to reach.
    results.sort((a, b) {
      final category = a.category.index.compareTo(b.category.index);
      if (category != 0) return category;
      final aDate = a.date;
      final bDate = b.date;
      if (aDate == null && bDate == null) {
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
    return results;
  }

  Future<List<SearchHit>> _searchTasks(String pattern) async {
    final rows =
        await (select(tasks)
              ..where(
                (t) =>
                    t.deletedAt.isNull() &
                    (t.title.like(pattern, escapeChar: r'\') |
                        t.notes.like(pattern, escapeChar: r'\')),
              )
              ..orderBy([
                (t) => OrderingTerm(
                  expression: t.updatedAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(limitPerCategory))
            .get();
    if (rows.isEmpty) return const [];

    final parentIds = rows
        .map((task) => task.parentTaskId)
        .whereType<int>()
        .toSet();
    final parentTitles = <int, String>{};
    if (parentIds.isNotEmpty) {
      final parents =
          await (select(tasks)..where((t) => t.id.isIn(parentIds))).get();
      for (final parent in parents) {
        parentTitles[parent.id] = parent.title;
      }
    }

    return [
      for (final task in rows)
        SearchHit(
          category: task.parentTaskId == null
              ? SearchCategory.task
              : SearchCategory.subtask,
          id: task.id,
          title: task.title,
          snippet: _snippet(task.notes),
          date: task.dueDate ?? task.updatedAt,
          parentId: task.parentTaskId,
          context: task.parentTaskId == null
              ? ''
              : (parentTitles[task.parentTaskId] ?? 'Parent task'),
        ),
    ];
  }

  Future<List<SearchHit>> _searchJournal(String pattern) async {
    final rows =
        await (select(journalEntries)
              ..where(
                (e) =>
                    e.deletedAt.isNull() &
                    (e.bestMoment.like(pattern, escapeChar: r'\') |
                        e.learned.like(pattern, escapeChar: r'\') |
                        e.thoughts.like(pattern, escapeChar: r'\') |
                        e.reflection.like(pattern, escapeChar: r'\') |
                        e.gratitude.like(pattern, escapeChar: r'\') |
                        e.dailyLearning.like(pattern, escapeChar: r'\') |
                        e.guidedReflection.like(pattern, escapeChar: r'\')),
              )
              ..orderBy([
                (e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc),
              ])
              ..limit(limitPerCategory))
            .get();
    return [
      for (final entry in rows)
        SearchHit(
          category: SearchCategory.journal,
          id: entry.id,
          title: entry.bestMoment.trim().isEmpty
              ? 'Journal entry'
              : entry.bestMoment.trim(),
          snippet: _snippet(
            [
              entry.gratitude,
              entry.dailyLearning,
              entry.learned,
              entry.thoughts,
              entry.reflection,
              entry.guidedReflection,
            ].firstWhere((value) => value.trim().isNotEmpty, orElse: () => ''),
          ),
          date: entry.date,
        ),
    ];
  }

  Future<List<SearchHit>> _searchHabits(String pattern) async {
    final rows =
        await (select(habits)
              ..where(
                (h) =>
                    h.deletedAt.isNull() &
                    (h.title.like(pattern, escapeChar: r'\') |
                        h.note.like(pattern, escapeChar: r'\')),
              )
              ..orderBy([
                (h) => OrderingTerm(
                  expression: h.updatedAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(limitPerCategory))
            .get();
    return [
      for (final habit in rows)
        SearchHit(
          category: SearchCategory.habit,
          id: habit.id,
          title: habit.title,
          snippet: _snippet(habit.note),
          date: habit.updatedAt,
        ),
    ];
  }

  Future<List<SearchHit>> _searchGoals(String pattern) async {
    final rows =
        await (select(longTermGoals)
              ..where(
                (g) =>
                    g.deletedAt.isNull() &
                    (g.title.like(pattern, escapeChar: r'\') |
                        g.description.like(pattern, escapeChar: r'\')),
              )
              ..orderBy([
                (g) => OrderingTerm(
                  expression: g.updatedAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(limitPerCategory))
            .get();
    return [
      for (final goal in rows)
        SearchHit(
          category: SearchCategory.goal,
          id: goal.id,
          title: goal.title,
          snippet: _snippet(goal.description),
          date: goal.deadline ?? goal.updatedAt,
        ),
    ];
  }

  Future<List<SearchHit>> _searchMilestones(String pattern) async {
    final rows =
        await (select(milestones)
              ..where(
                (m) =>
                    m.deletedAt.isNull() &
                    m.title.like(pattern, escapeChar: r'\'),
              )
              ..orderBy([
                (m) => OrderingTerm(
                  expression: m.updatedAt,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(limitPerCategory))
            .get();
    if (rows.isEmpty) return const [];

    final goalIds = rows.map((milestone) => milestone.goalId).toSet();
    final goals = await (select(
      longTermGoals,
    )..where((g) => g.id.isIn(goalIds) & g.deletedAt.isNull())).get();
    final goalTitles = {for (final goal in goals) goal.id: goal.title};

    return [
      for (final milestone in rows)
        if (goalTitles.containsKey(milestone.goalId))
          SearchHit(
            category: SearchCategory.milestone,
            id: milestone.id,
            title: milestone.title,
            date:
                milestone.dueDate ?? milestone.completedAt ?? milestone.updatedAt,
            parentId: milestone.goalId,
            context: goalTitles[milestone.goalId]!,
          ),
    ];
  }

  static String _pattern(String term) {
    final escaped = term
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return '%$escaped%';
  }

  static String _snippet(String value) {
    final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= 120) return clean;
    return '${clean.substring(0, 117)}…';
  }
}
