import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/focus_repository.dart';

void main() {
  late AppDatabase database;
  late FocusRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = FocusRepository(database.focusDao);
  });

  tearDown(() async => database.close());

  test('start, pause, resume and complete update one row', () async {
    var session = await repository.start(
      phase: FocusPhase.focus,
      plannedMinutes: 25,
    );
    expect(session.status, FocusStatus.running);

    session = await repository.pause(session.id);
    expect(session.status, FocusStatus.paused);

    session = await repository.resume(session.id);
    expect(session.status, FocusStatus.running);

    session = await repository.complete(session.id);
    expect(session.status, FocusStatus.completed);
    expect(session.endedAt, isNotNull);

    final rows = await database.select(database.focusSessions).get();
    expect(rows, hasLength(1));
  });

  test('completing twice cannot double count focused time', () async {
    final session = await repository.start(
      phase: FocusPhase.focus,
      plannedMinutes: 25,
    );
    await repository.complete(session.id);
    await repository.complete(session.id);

    final stats = await repository.statsFor(AppDate.today());
    expect(stats.sessions, 1);
    expect(stats.focusedSeconds, lessThanOrEqualTo(25 * 60));
  });

  test('restores a session that finished while the app was closed', () async {
    final now = DateTime.now();
    // Stay inside today so the session is counted by today's stats even when
    // the suite runs a few minutes after midnight.
    final start = DateTime(now.year, now.month, now.day);
    final id = await database.focusDao.insertSession(
      FocusSessionsCompanion.insert(
        taskId: const Value(null),
        phase: FocusPhase.focus,
        status: FocusStatus.running,
        plannedSeconds: 60,
        startedAt: start,
        lastResumedAt: Value(start),
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(await repository.restoreActive(), isNull);
    final restored = await database.focusDao.findById(id);
    expect(restored!.status, FocusStatus.completed);
    expect(restored.elapsedSeconds, 60);

    final stats = await repository.statsFor(AppDate.today());
    expect(stats.sessions, 1);
    expect(stats.focusedSeconds, 60);
  });

  test('a paused session is restored as paused, not completed', () async {
    final now = DateTime.now();
    final id = await database.focusDao.insertSession(
      FocusSessionsCompanion.insert(
        taskId: const Value(null),
        phase: FocusPhase.focus,
        status: FocusStatus.paused,
        plannedSeconds: 1500,
        elapsedSeconds: const Value(300),
        startedAt: now.subtract(const Duration(minutes: 10)),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final restored = await repository.restoreActive();
    expect(restored?.id, id);
    expect(restored?.status, FocusStatus.paused);
    expect(restored?.elapsedSeconds, 300);
  });

  test('distractions are recorded on the active session', () async {
    var session = await repository.start(
      phase: FocusPhase.focus,
      plannedMinutes: 10,
    );
    session = await repository.addDistraction(session.id);
    session = await repository.addDistraction(session.id);
    expect(session.interruptions, 2);
  });

  test('breaks are stored but excluded from focus totals', () async {
    final breakSession = await repository.start(
      phase: FocusPhase.shortBreak,
      plannedMinutes: 5,
    );
    await repository.complete(breakSession.id);

    final stats = await repository.statsFor(AppDate.today());
    expect(stats.sessions, 0);
    expect(stats.focusedSeconds, 0);
  });

  test('only one active session can exist', () async {
    await repository.start(phase: FocusPhase.focus, plannedMinutes: 10);
    expect(
      () => repository.start(phase: FocusPhase.focus, plannedMinutes: 10),
      throwsA(isA<Exception>()),
    );
  });
}
