import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/domain/goal_progress.dart';

void main() {
  GoalProgressInfo compute({
    GoalProgressSource source = GoalProgressSource.manual,
    double manual = 0,
    double target = 0,
    List<bool> milestones = const [],
    double tracked = 0,
  }) {
    return GoalProgressCalculator.compute(
      source: source,
      manualProgress: manual,
      targetValue: target,
      milestoneCompletion: milestones,
      trackedValue: tracked,
    );
  }

  test('manual progress is capped at the target', () {
    final progress = compute(manual: 7, target: 10);
    expect(progress.ratio, 0.7);
    expect(progress.isTargetReached, isFalse);
    expect(progress.progressLabel('pages'), '7 pages of 10 pages');
  });

  test('tracked progress ignores a manual value, preventing double counts', () {
    final progress = compute(
      source: GoalProgressSource.completedTasks,
      manual: 99,
      target: 10,
      tracked: 4,
    );
    expect(progress.current, 4);
    expect(progress.ratio, 0.4);
    expect(progress.isTargetReached, isFalse);
  });

  test('manual progress ignores tracked activity', () {
    final progress = compute(
      source: GoalProgressSource.manual,
      manual: 2,
      target: 10,
      tracked: 8,
    );
    expect(progress.current, 2);
  });

  test('a target is reached exactly at and above the value', () {
    expect(compute(manual: 10, target: 10).isTargetReached, isTrue);
    expect(compute(manual: 12, target: 10).ratio, 1);
  });

  test('goals without a target fall back to milestone progress', () {
    final progress = compute(milestones: [true, false, true]);
    expect(progress.ratio, closeTo(2 / 3, 0.001));
    expect(progress.progressLabel(''), '2 of 3 milestones');
    expect(progress.allMilestonesDone, isFalse);
  });

  test('a goal with neither target nor milestones has zero progress', () {
    final progress = compute();
    expect(progress.ratio, 0);
    expect(progress.percent, 0);
  });

  test('negative stored values are clamped to zero', () {
    final progress = compute(manual: -5, target: 10);
    expect(progress.current, 0);
  });
}
