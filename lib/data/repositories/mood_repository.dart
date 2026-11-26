import '../../core/constants/enums.dart';
import '../../core/utils/app_date.dart';
import '../database/daos/mood_dao.dart';

/// A mood entry flattened for the UI and statistics.
class MoodDay {
  const MoodDay({
    required this.date,
    required this.mood,
    this.note = '',
  });

  final DateTime date;
  final MoodType mood;
  final String note;
}

/// Statistics computed from real mood rows.
class MoodStatistics {
  const MoodStatistics({
    required this.counts,
    required this.total,
    this.dominant,
    this.averageScore,
  });

  static const empty = MoodStatistics(counts: {}, total: 0);

  final Map<MoodType, int> counts;
  final int total;
  final MoodType? dominant;

  /// Happy = 5 ... Angry = 1, so a trend is visible over time.
  final double? averageScore;

  double ratio(MoodType mood) {
    if (total == 0) return 0;
    return (counts[mood] ?? 0) / total;
  }

  static MoodStatistics from(List<MoodDay> entries) {
    if (entries.isEmpty) return MoodStatistics.empty;
    final counts = <MoodType, int>{};
    var score = 0.0;
    for (final entry in entries) {
      counts[entry.mood] = (counts[entry.mood] ?? 0) + 1;
      score += switch (entry.mood) {
        MoodType.happy => 5,
        MoodType.normal => 4,
        MoodType.tired => 3,
        MoodType.sad => 2,
        MoodType.angry => 1,
      };
    }
    final dominant = counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    return MoodStatistics(
      counts: counts,
      total: entries.length,
      dominant: dominant,
      averageScore: score / entries.length,
    );
  }
}

class MoodRepository {
  MoodRepository(this._dao);

  final MoodDao _dao;

  Stream<List<MoodDay>> watchAll() => _dao.watchAll().map(
        (rows) => rows
            .map((row) => MoodDay(date: row.date, mood: row.mood, note: row.note))
            .toList(),
      );

  Stream<List<MoodDay>> watchMonth(DateTime month) => watchAll().map(
        (days) => days
            .where((day) => AppDate.isSameMonth(day.date, month))
            .toList(),
      );

  Stream<MoodDay?> watchDay(DateTime day) => _dao.watchForDay(day).map(
        (row) =>
            row == null ? null : MoodDay(date: row.date, mood: row.mood, note: row.note),
      );

  Future<void> saveMood({
    required DateTime day,
    required MoodType mood,
    String note = '',
  }) =>
      _dao.saveForDay(day: day, mood: mood, note: note);

  Future<void> deleteMood(DateTime day) => _dao.deleteForDay(day);

  static MoodStatistics statistics(List<MoodDay> days) =>
      MoodStatistics.from(days);
}
