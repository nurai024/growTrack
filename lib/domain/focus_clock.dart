import 'dart:math' as math;

/// Wall-clock arithmetic for focus sessions.
///
/// The app never counts down in the background. It stores how much time had
/// already elapsed and when the session was last resumed; the remaining time is
/// derived from the real clock. That keeps a session correct across pauses,
/// backgrounding, process death and small device clock corrections.
abstract final class FocusClock {
  static int elapsedSeconds({
    required int storedSeconds,
    required DateTime? lastResumedAt,
    required DateTime now,
  }) {
    if (lastResumedAt == null) return storedSeconds;
    final extra = now.difference(lastResumedAt).inSeconds;
    // A negative delta means the clock moved backwards; never subtract time.
    return storedSeconds + math.max(0, extra);
  }

  static int remainingSeconds({
    required int plannedSeconds,
    required int storedSeconds,
    required DateTime? lastResumedAt,
    required DateTime now,
  }) {
    final elapsed = elapsedSeconds(
      storedSeconds: storedSeconds,
      lastResumedAt: lastResumedAt,
      now: now,
    );
    return math.max(0, plannedSeconds - elapsed);
  }

  static bool isFinished({
    required int plannedSeconds,
    required int storedSeconds,
    required DateTime? lastResumedAt,
    required DateTime now,
  }) {
    return remainingSeconds(
          plannedSeconds: plannedSeconds,
          storedSeconds: storedSeconds,
          lastResumedAt: lastResumedAt,
          now: now,
        ) ==
        0;
  }

  /// Clock label used by the focus ring (minutes may exceed 60).
  static String label(int seconds) {
    final safe = math.max(0, seconds);
    final minutes = safe ~/ 60;
    final rest = safe % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${rest.toString().padLeft(2, '0')}';
  }
}
