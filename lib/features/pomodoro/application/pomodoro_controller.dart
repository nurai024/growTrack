import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/focus_repository.dart';
import '../../../domain/focus_clock.dart';

/// Everything the focus screen renders. Remaining time is derived from the
/// wall clock each tick rather than decremented, which keeps it correct after
/// pausing, backgrounding or a restart.
class FocusViewState {
  const FocusViewState({
    required this.loading,
    this.session,
    this.stats = FocusStats.empty,
    this.history = const [],
    this.taskTitles = const {},
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.longBreakEvery = 4,
    this.busy = false,
    this.message,
    this.error,
  });

  final bool loading;
  final FocusSession? session;
  final FocusStats stats;
  final List<FocusSession> history;
  final Map<int, String> taskTitles;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int longBreakEvery;
  final bool busy;
  final String? message;
  final String? error;

  bool get hasSession => session != null;

  FocusPhase get phase => session?.phase ?? FocusPhase.focus;

  bool get running => session?.status == FocusStatus.running;

  bool get paused => session?.status == FocusStatus.paused;

  int elapsedSeconds(DateTime now) {
    final current = session;
    if (current == null) return 0;
    return FocusClock.elapsedSeconds(
      storedSeconds: current.elapsedSeconds,
      lastResumedAt: current.lastResumedAt,
      now: now,
    );
  }

  int remainingSeconds(DateTime now) {
    final current = session;
    if (current == null) return 0;
    return FocusClock.remainingSeconds(
      plannedSeconds: current.plannedSeconds,
      storedSeconds: current.elapsedSeconds,
      lastResumedAt: current.lastResumedAt,
      now: now,
    );
  }

  double progress(DateTime now) {
    final current = session;
    if (current == null || current.plannedSeconds == 0) return 0;
    return (1 - (remainingSeconds(now) / current.plannedSeconds)).clamp(0, 1);
  }

  String clock(DateTime now) => FocusClock.label(remainingSeconds(now));

  int get plannedBreakMinutes =>
      phase == FocusPhase.longBreak ? longBreakMinutes : shortBreakMinutes;

  FocusViewState copyWith({
    bool? loading,
    FocusSession? session,
    bool clearSession = false,
    FocusStats? stats,
    List<FocusSession>? history,
    Map<int, String>? taskTitles,
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakEvery,
    bool? busy,
    String? message,
    bool clearMessage = false,
    String? error,
    bool clearError = false,
  }) {
    return FocusViewState(
      loading: loading ?? this.loading,
      session: clearSession ? null : (session ?? this.session),
      stats: stats ?? this.stats,
      history: history ?? this.history,
      taskTitles: taskTitles ?? this.taskTitles,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      longBreakEvery: longBreakEvery ?? this.longBreakEvery,
      busy: busy ?? this.busy,
      message: clearMessage ? null : (message ?? this.message),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Persistent focus timer. All state that matters is in SQLite, so the app can
/// be killed mid-session and the same countdown is restored on launch.
class FocusController extends Notifier<FocusViewState> {
  Timer? _ticker;
  bool _disposed = false;
  bool _completing = false;

  @override
  FocusViewState build() {
    ref.onDispose(() {
      _disposed = true;
      _ticker?.cancel();
      _ticker = null;
    });
    Future<void>.microtask(load);
    return const FocusViewState(loading: true);
  }

  FocusRepository get _repository => ref.read(focusRepositoryProvider);

  Future<void> load() async {
    try {
      final settings = await ref.read(settingsRepositoryProvider).ensureRow();
      final active = await _repository.restoreActive();
      final stats = await _repository.statsFor(AppDate.today());
      final history = await _repository.watchHistory(limit: 15).first;
      if (_disposed) return;
      state = state.copyWith(
        loading: false,
        session: active,
        clearSession: active == null,
        stats: stats,
        history: history,
        taskTitles: await _titlesFor(history, active),
        focusMinutes: settings.focusMinutes,
        shortBreakMinutes: settings.shortBreakMinutes,
        longBreakMinutes: settings.longBreakMinutes,
        longBreakEvery: settings.longBreakEvery,
        clearError: true,
      );
      _syncTicker();
      if (active != null) unawaited(_syncFocusNotification(active));
    } catch (error) {
      if (_disposed) return;
      state = state.copyWith(loading: false, error: messageFor(error));
    }
  }

  /// Keeps the completion alert in sync with the stored session. Paused or
  /// finished sessions cancel it so the user is never pinged about a timer that
  /// is no longer running.
  Future<void> _syncFocusNotification(FocusSession session) async {
    try {
      final settings = await ref.read(settingsRepositoryProvider).ensureRow();
      final remaining = FocusClock.remainingSeconds(
        plannedSeconds: session.plannedSeconds,
        storedSeconds: session.elapsedSeconds,
        lastResumedAt: session.lastResumedAt,
        now: DateTime.now(),
      );
      await ref
          .read(notificationCoordinatorProvider)
          .scheduleFocusCompletion(
            session: session,
            remainingSeconds: remaining,
            enabled: settings.focusNotifications,
          );
    } catch (_) {
      // Notification scheduling is best-effort; the timer keeps working.
    }
  }

  /// Called when the app resumes so a session that finished in the background
  /// is completed immediately instead of showing a frozen 00:00.
  void syncClock() {
    final current = state.session;
    if (current == null) return;
    if (current.status == FocusStatus.running &&
        FocusClock.isFinished(
          plannedSeconds: current.plannedSeconds,
          storedSeconds: current.elapsedSeconds,
          lastResumedAt: current.lastResumedAt,
          now: DateTime.now(),
        )) {
      _completeCurrent();
      return;
    }
    state = state.copyWith();
  }

  Future<void> startFocus({int? taskId}) =>
      _start(FocusPhase.focus, state.focusMinutes, taskId);

  Future<void> startBreak(FocusPhase phase) => _start(
    phase,
    phase == FocusPhase.longBreak
        ? state.longBreakMinutes
        : state.shortBreakMinutes,
    null,
  );

  Future<void> _start(FocusPhase phase, int minutes, int? taskId) async {
    if (state.busy || state.session != null) return;
    state = state.copyWith(busy: true, clearError: true, clearMessage: true);
    try {
      final session = await _repository.start(
        phase: phase,
        plannedMinutes: minutes,
        taskId: taskId,
      );
      if (_disposed) return;
      state = state.copyWith(
        busy: false,
        session: session,
        taskTitles: await _titlesFor(state.history, session),
      );
      _syncTicker();
      unawaited(_syncFocusNotification(session));
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(busy: false, error: error.message);
    }
  }

  Future<void> pause() => _update(_repository.pause, 'Session paused');

  Future<void> resume() => _update(_repository.resume, 'Session resumed');

  Future<void> cancel() async {
    final session = state.session;
    if (session == null || state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _repository.cancel(session.id);
      unawaited(
        ref.read(notificationCoordinatorProvider).cancelFocusCompletion(),
      );
      await _reloadAfterSession('Session cancelled');
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(busy: false, error: error.message);
    }
  }

  /// Ends a session early and keeps the time actually focused.
  Future<void> finishEarly() async {
    final session = state.session;
    if (session == null || state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      await _completeSession(session, message: 'Session saved');
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(busy: false, error: error.message);
    }
  }

  Future<void> recordDistraction() async {
    final session = state.session;
    if (session == null || state.busy) return;
    try {
      final updated = await _repository.addDistraction(session.id);
      if (_disposed) return;
      state = state.copyWith(session: updated);
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(error: error.message);
    }
  }

  Future<void> setPreferences({
    required int focusMinutes,
    required int shortBreakMinutes,
    required int longBreakMinutes,
    required int longBreakEvery,
  }) async {
    if (focusMinutes < 5 || focusMinutes > 120) {
      state = state.copyWith(error: 'Focus length must be 5–120 minutes.');
      return;
    }
    if (shortBreakMinutes < 1 ||
        shortBreakMinutes > 60 ||
        longBreakMinutes < 1 ||
        longBreakMinutes > 90) {
      state = state.copyWith(error: 'Break lengths are out of range.');
      return;
    }
    if (longBreakEvery < 2 || longBreakEvery > 8) {
      state = state.copyWith(error: 'Choose a long break every 2–8 sessions.');
      return;
    }
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setFocusPreferences(
            focusMinutes: focusMinutes,
            shortBreakMinutes: shortBreakMinutes,
            longBreakMinutes: longBreakMinutes,
            longBreakEvery: longBreakEvery,
          );
      if (_disposed) return;
      state = state.copyWith(
        focusMinutes: focusMinutes,
        shortBreakMinutes: shortBreakMinutes,
        longBreakMinutes: longBreakMinutes,
        longBreakEvery: longBreakEvery,
        message: 'Session lengths updated',
      );
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(error: error.message);
    }
  }

  void clearMessage() => state = state.copyWith(clearMessage: true);

  void clearError() => state = state.copyWith(clearError: true);

  Future<void> _update(
    Future<FocusSession> Function(int id) action,
    String message,
  ) async {
    final session = state.session;
    if (session == null || state.busy) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final updated = await action(session.id);
      if (_disposed) return;
      state = state.copyWith(busy: false, session: updated, message: message);
      _syncTicker();
      unawaited(_syncFocusNotification(updated));
    } on AppException catch (error) {
      if (_disposed) return;
      state = state.copyWith(busy: false, error: error.message);
    }
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    if (state.session?.status != FocusStatus.running) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      syncClock();
    });
  }

  Future<void> _completeCurrent() async {
    if (_completing) return;
    _completing = true;
    final session = state.session;
    try {
      if (session != null) {
        await _completeSession(session, message: 'Focus session complete');
      }
    } finally {
      _completing = false;
    }
  }

  Future<void> _completeSession(
    FocusSession session, {
    required String message,
  }) async {
    await _repository.complete(session.id);
    unawaited(
      ref.read(notificationCoordinatorProvider).cancelFocusCompletion(),
    );
    final isBreak = session.phase.isBreak;
    await _reloadAfterSession(
      isBreak
          ? 'Break finished — ready to focus again'
          : 'Focus complete. A short break will keep the momentum going.',
    );
    // The scheduled completion notification handles the alert even when the
    // app is in the background; the in-app snackbar above is the foreground
    // confirmation. Nothing is posted twice.
  }

  Future<void> _reloadAfterSession(String message) async {
    final stats = await _repository.statsFor(AppDate.today());
    final history = await _repository.watchHistory(limit: 15).first;
    if (_disposed) return;
    state = state.copyWith(
      busy: false,
      clearSession: true,
      stats: stats,
      history: history,
      taskTitles: await _titlesFor(history, null),
      message: message,
    );
    _syncTicker();
  }

  Future<Map<int, String>> _titlesFor(
    List<FocusSession> history,
    FocusSession? active,
  ) async {
    final ids = <int>{
      for (final session in history)
        if (session.taskId != null) session.taskId!,
      if (active?.taskId != null) active!.taskId!,
    };
    if (ids.isEmpty) return const {};
    final repository = ref.read(taskRepositoryProvider);
    final titles = <int, String>{};
    for (final id in ids) {
      final task = await repository.findById(id);
      if (task != null) titles[id] = task.title;
    }
    return titles;
  }
}

final focusControllerProvider =
    NotifierProvider<FocusController, FocusViewState>(FocusController.new);
