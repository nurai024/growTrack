import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/focus_clock.dart';

void main() {
  final now = DateTime(2026, 11, 28, 12);

  test('adds wall-clock time since the last resume', () {
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: 60,
      lastResumedAt: now.subtract(const Duration(minutes: 2)),
      now: now,
    );
    expect(elapsed, 180);
  });

  test('a paused session does not gain time', () {
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: 120,
      lastResumedAt: null,
      now: now.add(const Duration(hours: 3)),
    );
    expect(elapsed, 120);
  });

  test('never subtracts time when the device clock moves backwards', () {
    final elapsed = FocusClock.elapsedSeconds(
      storedSeconds: 300,
      lastResumedAt: now.add(const Duration(minutes: 10)),
      now: now,
    );
    expect(elapsed, 300);
  });

  test('remaining time is clamped and finish detection is exact', () {
    expect(
      FocusClock.remainingSeconds(
        plannedSeconds: 1500,
        storedSeconds: 1500,
        lastResumedAt: now,
        now: now,
      ),
      0,
    );
    expect(
      FocusClock.isFinished(
        plannedSeconds: 60,
        storedSeconds: 0,
        lastResumedAt: now.subtract(const Duration(seconds: 59)),
        now: now,
      ),
      isFalse,
    );
    expect(
      FocusClock.isFinished(
        plannedSeconds: 60,
        storedSeconds: 0,
        lastResumedAt: now.subtract(const Duration(seconds: 60)),
        now: now,
      ),
      isTrue,
    );
  });

  test('labels minutes and seconds', () {
    expect(FocusClock.label(0), '00:00');
    expect(FocusClock.label(65), '01:05');
    expect(FocusClock.label(25 * 60), '25:00');
  });
}
