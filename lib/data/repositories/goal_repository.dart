import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../database/daos/goal_dao.dart';

export '../database/daos/goal_dao.dart' show GoalWithProgress;

/// Daily goal targets and progress.
class GoalRepository {
  GoalRepository(this._dao);

  final GoalDao _dao;

  Stream<List<GoalWithProgress>> watchDay(DateTime day) => _dao.watchDay(day);

  Stream<List<GoalWithProgress>> watchRecentDays() => _dao.watchAllDays();

  Future<void> setTarget({
    required DateTime day,
    required GoalType type,
    required double targetHours,
  }) {
    if (targetHours.isNaN || targetHours.isInfinite) {
      throw const ValidationException('Target hours must be a number.');
    }
    if (targetHours < 0 || targetHours > 12) {
      throw const ValidationException(
        'Targets must be between 0 and 12 hours.',
      );
    }
    return _dao.setTarget(day: day, type: type, targetHours: targetHours);
  }

  /// Logs one activity session. [sessionKey] makes a retried log idempotent;
  /// omit it only for callers that genuinely want another additive session.
  Future<void> logProgress({
    required GoalWithProgress goal,
    required double hours,
    String? sessionKey,
  }) {
    if (hours.isNaN || hours.isInfinite) {
      throw const ValidationException('Hours must be a number.');
    }
    if (hours < 0) {
      throw const ValidationException('Hours cannot be negative.');
    }
    return _dao.addProgress(
      goal: goal.goal,
      hoursToAdd: hours,
      sessionKey: sessionKey,
    );
  }

  /// Unique key for one user-initiated progress log. Timestamp plus counter
  /// keeps keys ordered and collision-free even within the same millisecond.
  static int _sessionCounter = 0;

  static String newSessionKey() {
    _sessionCounter++;
    return '${DateTime.now().microsecondsSinceEpoch}-$_sessionCounter';
  }

  Future<void> setProgress({
    required GoalWithProgress goal,
    required double hours,
  }) {
    if (hours.isNaN || hours.isInfinite || hours < 0 || hours > 24) {
      throw const ValidationException('Progress must be between 0 and 24.');
    }
    return _dao.setProgress(goal: goal.goal, achievedHours: hours);
  }

  /// Achieved hours per goal type across the full history.
  Future<Map<GoalType, double>> achievedHoursByType() =>
      _dao.achievedHoursByType();

  Future<Map<GoalType, double>> completionForRange(
    DateTime from,
    DateTime to,
  ) => _dao.completionForRange(from, to);

  /// Minutes are the natural unit for reading and workouts, so the editor
  /// converts them here rather than in the widget.
  static double minutesToHours(int minutes) => minutes / 60;
}
