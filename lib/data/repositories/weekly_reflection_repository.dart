import '../../core/errors/app_exception.dart';
import '../database/app_database.dart';
import '../database/daos/weekly_reflection_dao.dart';

class WeeklyReflectionDraft {
  const WeeklyReflectionDraft({
    required this.weekStart,
    this.gratitude = '',
    this.dailyLearning = '',
    this.energyLevel = 3,
    this.guidedReflection = '',
    this.reflection = '',
  });

  final DateTime weekStart;
  final String gratitude;
  final String dailyLearning;
  final int energyLevel;
  final String guidedReflection;
  final String reflection;

  bool get isEmpty =>
      gratitude.trim().isEmpty &&
      dailyLearning.trim().isEmpty &&
      guidedReflection.trim().isEmpty &&
      reflection.trim().isEmpty;
}

class WeeklyReflectionRepository {
  WeeklyReflectionRepository(this._dao);

  final WeeklyReflectionDao _dao;

  Stream<List<WeeklyReflection>> watchAll() => _dao.watchAll();
  Stream<WeeklyReflection?> watchWeek(DateTime day) =>
      _dao.watchWeek(day);
  Future<WeeklyReflection?> findWeek(DateTime day) => _dao.findByWeek(day);

  Future<int> save(WeeklyReflectionDraft draft) {
    if (draft.isEmpty) {
      throw const ValidationException('Write at least one field before saving.');
    }
    return _dao.upsert(
      weekStart: draft.weekStart,
      gratitude: draft.gratitude.trim(),
      dailyLearning: draft.dailyLearning.trim(),
      energyLevel: draft.energyLevel,
      guidedReflection: draft.guidedReflection.trim(),
      reflection: draft.reflection.trim(),
    );
  }

  Future<void> delete(int id) => _dao.deleteEntry(id);
}
