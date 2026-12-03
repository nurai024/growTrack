import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/app_date.dart';
import '../../domain/focus_clock.dart';
import '../database/app_database.dart';
import '../database/daos/focus_dao.dart';

/// Aggregated focus numbers for a single day.
class FocusStats {
  const FocusStats({
    required this.sessions,
    required this.focusedSeconds,
    required this.interruptions,
  });

  static const empty = FocusStats(
    sessions: 0,
    focusedSeconds: 0,
    interruptions: 0,
  );

  final int sessions;
  final int focusedSeconds;
  final int interruptions;

  // Whole minutes, matching the session history and the live timer. Rounding
  // up would make a 9m40s block appear as 10m in stats but 9m in history.
  int get focusedMinutes => focusedSeconds ~/ 60;
}

/// Persistent focus sessions. Every action updates the same row, so a completed
/// session can never be counted twice, and focus minutes remain separate from
/// the manually logged productivity hours.
class FocusRepository {
  FocusRepository(this._dao);

  final FocusDao _dao;

  static const int minPlannedMinutes = 1;
  static const int maxPlannedMinutes = 180;

  /// Loads a session that was running or paused when the app was closed.
  ///
  /// If its planned time already elapsed while the app was away, the session is
  /// completed now and null is returned.
  Future<FocusSession?> restoreActive() async {
    final session = await _dao.activeSession();
    if (session == null) return null;
    final now = DateTime.now();
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: session.elapsedSeconds,
      lastResumedAt: session.lastResumedAt,
      now: now,
    );
    if (elapsed >= session.plannedSeconds) {
      await _dao.updateSession(
        FocusSessionsCompanion(
          id: Value(session.id),
          status: const Value(FocusStatus.completed),
          elapsedSeconds: Value(session.plannedSeconds),
          endedAt: Value(now),
          lastResumedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
      return null;
    }
    return session;
  }

  Future<FocusSession> start({
    required FocusPhase phase,
    required int plannedMinutes,
    int? taskId,
  }) async {
    if (plannedMinutes < minPlannedMinutes ||
        plannedMinutes > maxPlannedMinutes) {
      throw const ValidationException(
        'Session length must be between 1 and 180 minutes.',
      );
    }
    final active = await _dao.activeSession();
    if (active != null) {
      throw const ValidationException(
        'Finish or cancel the current session first.',
      );
    }
    final now = DateTime.now();
    final id = await _dao.insertSession(
      FocusSessionsCompanion.insert(
        taskId: Value(taskId),
        phase: phase,
        status: FocusStatus.running,
        plannedSeconds: plannedMinutes * 60,
        startedAt: now,
        lastResumedAt: Value(now),
        createdAt: now,
        updatedAt: now,
      ),
    );
    return (await _dao.findById(id))!;
  }

  Future<FocusSession> pause(int id) async {
    final session = await _requireActive(id);
    if (session.status != FocusStatus.running) return session;
    final now = DateTime.now();
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: session.elapsedSeconds,
      lastResumedAt: session.lastResumedAt,
      now: now,
    );
    await _dao.updateSession(
      FocusSessionsCompanion(
        id: Value(id),
        status: const Value(FocusStatus.paused),
        elapsedSeconds: Value(elapsed),
        lastResumedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
    return (await _dao.findById(id))!;
  }

  Future<FocusSession> resume(int id) async {
    final session = await _requireActive(id);
    if (session.status != FocusStatus.paused) return session;
    final now = DateTime.now();
    await _dao.updateSession(
      FocusSessionsCompanion(
        id: Value(id),
        status: const Value(FocusStatus.running),
        lastResumedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    return (await _dao.findById(id))!;
  }

  Future<FocusSession> cancel(int id) async {
    final session = await _requireActive(id);
    final now = DateTime.now();
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: session.elapsedSeconds,
      lastResumedAt: session.lastResumedAt,
      now: now,
    );
    await _dao.updateSession(
      FocusSessionsCompanion(
        id: Value(id),
        status: const Value(FocusStatus.cancelled),
        elapsedSeconds: Value(elapsed),
        endedAt: Value(now),
        lastResumedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
    return (await _dao.findById(id))!;
  }

  /// Completes a session, capping the recorded time at the planned length.
  /// Repeating the call is a no-op, which prevents duplicate counted time.
  Future<FocusSession> complete(int id) async {
    final session = await _dao.findById(id);
    if (session == null) {
      throw const NotFoundException('That session no longer exists.');
    }
    if (session.status == FocusStatus.completed ||
        session.status == FocusStatus.cancelled) {
      return session;
    }
    final now = DateTime.now();
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: session.elapsedSeconds,
      lastResumedAt: session.lastResumedAt,
      now: now,
    ).clamp(0, session.plannedSeconds);
    await _dao.updateSession(
      FocusSessionsCompanion(
        id: Value(id),
        status: const Value(FocusStatus.completed),
        elapsedSeconds: Value(elapsed),
        endedAt: Value(now),
        lastResumedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
    return (await _dao.findById(id))!;
  }

  Future<FocusSession> addDistraction(int id) async {
    final session = await _requireActive(id);
    await _dao.updateSession(
      FocusSessionsCompanion(
        id: Value(id),
        interruptions: Value(session.interruptions + 1),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return (await _dao.findById(id))!;
  }

  Stream<List<FocusSession>> watchHistory({int limit = 30}) =>
      _dao.watchCompletedFocus(limit: limit);

  /// Focus minutes from completed focus phases in `[from, to)`. Breaks and
  /// cancelled sessions are excluded so the number matches the session history.
  Future<int> completedMinutesBetween(DateTime from, DateTime to) async {
    final sessions = await _dao.completedFocusBetween(
      AppDate.dateOnly(from),
      AppDate.dateOnly(to),
    );
    final seconds = sessions.fold<int>(
      0,
      (total, session) => total + session.elapsedSeconds,
    );
    return seconds ~/ 60;
  }

  /// Completed focus phases in `[from, to)`, used by the weekly review.
  Future<List<FocusSession>> completedSessionsBetween(
    DateTime from,
    DateTime to,
  ) => _dao.completedFocusBetween(AppDate.dateOnly(from), AppDate.dateOnly(to));

  /// All-time completed focus sessions, used by achievement milestones.
  Future<int> completedSessionCount() => _dao.completedFocusCount();

  Future<FocusStats> statsFor(DateTime day) async {
    final start = AppDate.dateOnly(day);
    final sessions = await _dao.completedFocusBetween(
      start,
      AppDate.addDays(start, 1),
    );
    var seconds = 0;
    var interruptions = 0;
    for (final session in sessions) {
      seconds += session.elapsedSeconds;
      interruptions += session.interruptions;
    }
    return FocusStats(
      sessions: sessions.length,
      focusedSeconds: seconds,
      interruptions: interruptions,
    );
  }

  Future<FocusSession> _requireActive(int id) async {
    final session = await _dao.findById(id);
    if (session == null) {
      throw const NotFoundException('That session no longer exists.');
    }
    return session;
  }
}
