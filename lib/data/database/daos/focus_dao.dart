import 'package:drift/drift.dart';

import '../app_database.dart';

import '../../../core/constants/enums.dart';
import '../tables.dart';

part 'focus_dao.g.dart';

@DriftAccessor(tables: [FocusSessions])
class FocusDao extends DatabaseAccessor<AppDatabase> with _$FocusDaoMixin {
  FocusDao(super.db);

  /// The newest session that is still running or paused. The app never keeps
  /// more than one active session.
  Future<FocusSession?> activeSession() {
    return (select(focusSessions)
          ..where(
            (s) =>
                s.status.equalsValue(FocusStatus.running) |
                s.status.equalsValue(FocusStatus.paused),
          )
          ..orderBy([
            (s) =>
                OrderingTerm(expression: s.startedAt, mode: OrderingMode.desc),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<FocusSession?> findById(int id) =>
      (select(focusSessions)..where((s) => s.id.equals(id))).getSingleOrNull();

  Future<int> insertSession(FocusSessionsCompanion entry) =>
      into(focusSessions).insert(entry);

  Future<bool> updateSession(FocusSessionsCompanion entry) async {
    if (!entry.id.present) return false;
    final updated = await (update(
      focusSessions,
    )..where((s) => s.id.equals(entry.id.value))).write(entry);
    return updated > 0;
  }

  /// Marks any leftover active row as cancelled. Used when a fresh session is
  /// started so two timers can never count at the same time.
  Future<int> cancelActive(DateTime now) {
    return (update(focusSessions)..where(
          (s) =>
              s.status.equalsValue(FocusStatus.running) |
              s.status.equalsValue(FocusStatus.paused),
        ))
        .write(
          FocusSessionsCompanion(
            status: const Value(FocusStatus.cancelled),
            endedAt: Value(now),
            lastResumedAt: const Value(null),
            updatedAt: Value(now),
          ),
        );
  }

  /// Completed focus phases only: breaks are stored too, but campaign totals
  /// must not count recovery time as deep work.
  Stream<List<FocusSession>> watchCompletedFocus({int limit = 30}) {
    return (select(focusSessions)
          ..where(
            (s) =>
                s.status.equalsValue(FocusStatus.completed) &
                s.phase.equalsValue(FocusPhase.focus),
          )
          ..orderBy([
            (s) =>
                OrderingTerm(expression: s.startedAt, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .watch();
  }

  /// Number of completed focus phases across the whole history. Used by
  /// achievement milestones, never by daily statistics.
  Future<int> completedFocusCount() async {
    final count = focusSessions.id.count();
    final query = selectOnly(focusSessions)
      ..addColumns([count])
      ..where(
        focusSessions.status.equalsValue(FocusStatus.completed) &
            focusSessions.phase.equalsValue(FocusPhase.focus),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<FocusSession>> completedFocusBetween(DateTime from, DateTime to) {
    return (select(focusSessions)
          ..where(
            (s) =>
                s.status.equalsValue(FocusStatus.completed) &
                s.phase.equalsValue(FocusPhase.focus) &
                s.startedAt.isBiggerOrEqualValue(from) &
                s.startedAt.isSmallerThanValue(to),
          )
          ..orderBy([(s) => OrderingTerm(expression: s.startedAt)]))
        .get();
  }

  Future<void> clearAll() => delete(focusSessions).go();
}
