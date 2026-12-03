import '../core/constants/enums.dart';

/// A goal's numeric progress plus the milestone checkpoint summary.
///
/// Only one progress source contributes to [current]. Tracked activity is
/// never added on top of a manual value, so switching sources cannot
/// double-count the same work.
class GoalProgressInfo {
  const GoalProgressInfo({
    required this.current,
    required this.target,
    required this.completedMilestones,
    required this.totalMilestones,
  });

  final double current;
  final double target;
  final int completedMilestones;
  final int totalMilestones;

  /// Numeric progress towards the measurable target. Goals without a target
  /// fall back to milestone completion, which is the only progress they have.
  double get ratio {
    if (target > 0) return (current / target).clamp(0, 1).toDouble();
    if (totalMilestones > 0) {
      return (completedMilestones / totalMilestones).clamp(0, 1).toDouble();
    }
    return 0;
  }

  double get percent => ratio * 100;

  bool get isTargetReached => target > 0 && current >= target;

  bool get allMilestonesDone =>
      totalMilestones > 0 && completedMilestones == totalMilestones;

  String progressLabel(String unit) {
    if (target > 0) {
      final suffix = unit.trim().isEmpty ? '' : ' ${unit.trim()}';
      return '${_format(current)}$suffix of ${_format(target)}$suffix';
    }
    return '$completedMilestones of $totalMilestones milestones';
  }

  static String _format(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }
}

/// Builds [GoalProgressInfo] from stored values. Keeping this pure makes the
/// no-double-count rule easy to test.
abstract final class GoalProgressCalculator {
  static GoalProgressInfo compute({
    required GoalProgressSource source,
    required double manualProgress,
    required double targetValue,
    required List<bool> milestoneCompletion,
    required double trackedValue,
  }) {
    final completed = milestoneCompletion.where((done) => done).length;
    final current = source == GoalProgressSource.manual
        ? manualProgress
        : trackedValue;
    return GoalProgressInfo(
      current: current < 0 ? 0 : current,
      target: targetValue < 0 ? 0 : targetValue,
      completedMilestones: completed,
      totalMilestones: milestoneCompletion.length,
    );
  }
}
