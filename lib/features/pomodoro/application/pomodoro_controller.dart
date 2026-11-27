import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/di_providers.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

class PomodoroState {
  const PomodoroState({
    required this.phase,
    required this.remaining,
    required this.total,
    required this.running,
    required this.completedFocusSessions,
    this.focusLength = const Duration(minutes: 25),
    this.breakLength = const Duration(minutes: 5),
  });

  final PomodoroPhase phase;
  final Duration remaining;
  final Duration total;
  final bool running;
  final int completedFocusSessions;
  final Duration focusLength;
  final Duration breakLength;

  double get progress {
    if (total.inSeconds == 0) return 0;
    return 1 - (remaining.inSeconds / total.inSeconds).clamp(0, 1);
  }

  String get label => switch (phase) {
    PomodoroPhase.focus => 'Focus',
    PomodoroPhase.shortBreak => 'Short break',
    PomodoroPhase.longBreak => 'Long break',
  };

  String get clock {
    final minutes = remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return '$minutes:$seconds';
  }

  PomodoroState copyWith({
    PomodoroPhase? phase,
    Duration? remaining,
    Duration? total,
    bool? running,
    int? completedFocusSessions,
    Duration? focusLength,
    Duration? breakLength,
  }) {
    return PomodoroState(
      phase: phase ?? this.phase,
      remaining: remaining ?? this.remaining,
      total: total ?? this.total,
      running: running ?? this.running,
      completedFocusSessions:
          completedFocusSessions ?? this.completedFocusSessions,
      focusLength: focusLength ?? this.focusLength,
      breakLength: breakLength ?? this.breakLength,
    );
  }
}

/// Pomodoro timer held in a Notifier so it keeps running across rebuilds.
class PomodoroController extends Notifier<PomodoroState> {
  Timer? _timer;

  @override
  PomodoroState build() {
    ref.onDispose(() => _timer?.cancel());
    const focus = Duration(minutes: 25);
    return const PomodoroState(
      phase: PomodoroPhase.focus,
      remaining: focus,
      total: focus,
      running: false,
      completedFocusSessions: 0,
    );
  }

  void start() {
    if (state.running) return;
    state = state.copyWith(running: true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void pause() {
    _timer?.cancel();
    state = state.copyWith(running: false);
  }

  void reset() {
    _timer?.cancel();
    final duration = _durationFor(state.phase);
    state = state.copyWith(
      running: false,
      remaining: duration,
      total: duration,
    );
  }

  void skipPhase() {
    _timer?.cancel();
    _moveToNextPhase();
  }

  void _tick() {
    final next = state.remaining - const Duration(seconds: 1);
    if (next.inSeconds > 0) {
      state = state.copyWith(remaining: next);
      return;
    }
    _timer?.cancel();
    _moveToNextPhase(completed: true);
  }

  void _moveToNextPhase({bool completed = false}) {
    if (completed && state.phase == PomodoroPhase.focus) {
      final sessions = state.completedFocusSessions + 1;
      final isLong = sessions % 4 == 0;
      final nextPhase = isLong
          ? PomodoroPhase.longBreak
          : PomodoroPhase.shortBreak;
      final duration = isLong ? const Duration(minutes: 15) : state.breakLength;
      state = state.copyWith(
        phase: nextPhase,
        remaining: duration,
        total: duration,
        running: false,
        completedFocusSessions: sessions,
      );
      ref
          .read(notificationServiceProvider)
          .showReminder(
            title: 'Focus session complete',
            body:
                'Session $sessions done. Take a ${isLong ? 'long' : 'short'} break.',
            id: 2001,
          );
      return;
    }

    const focusDuration = Duration(minutes: 25);
    state = state.copyWith(
      phase: PomodoroPhase.focus,
      remaining: focusDuration,
      total: focusDuration,
      running: false,
    );
  }

  Duration _durationFor(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => const Duration(minutes: 25),
    PomodoroPhase.shortBreak => state.breakLength,
    PomodoroPhase.longBreak => const Duration(minutes: 15),
  };
}

final pomodoroControllerProvider =
    NotifierProvider<PomodoroController, PomodoroState>(PomodoroController.new);
