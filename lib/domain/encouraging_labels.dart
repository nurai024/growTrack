/// Encouraging copy derived from real numbers.
///
/// Each label describes what the data shows in plain language. The wording
/// avoids judgement so a low week reads as information, not failure, and the
/// raw percentage is always shown next to it.
abstract final class EncouragingLabels {
  static String productivity(double percentage) {
    if (percentage.isNaN || percentage <= 0) return 'Ready when you are';
    if (percentage >= 85) return 'Peak flow';
    if (percentage >= 65) return 'Strong rhythm';
    if (percentage >= 40) return 'Steady momentum';
    return 'Finding your rhythm';
  }

  /// [rate] is 0..1, [scheduledDays] tells the user what the ratio is based on.
  static String habitCompletion(double rate, {int scheduledDays = 0}) {
    if (scheduledDays == 0) return 'Nothing scheduled yet';
    if (rate >= 0.9) return 'Almost automatic';
    if (rate >= 0.7) return 'Building a routine';
    if (rate >= 0.4) return 'Taking shape';
    return 'A smaller version would help';
  }

  static String journalConsistency(int daysOutOfSeven) {
    if (daysOutOfSeven >= 6) return 'A steady reflective habit';
    if (daysOutOfSeven >= 3) return 'A good reflective week';
    if (daysOutOfSeven >= 1) return 'You showed up this week';
    return 'One line is enough to start';
  }

  static String focus(int minutes) {
    if (minutes <= 0) return 'No focus time logged yet';
    if (minutes >= 300) return 'Deep work is a habit';
    if (minutes >= 120) return 'Solid focus time';
    if (minutes >= 30) return 'Focus is growing';
    return 'A start is a start';
  }

  static String goalProgress(double percent) {
    if (percent >= 100) return 'Complete';
    if (percent >= 75) return 'Close to the finish';
    if (percent >= 40) return 'Halfway territory';
    if (percent > 0) return 'Moving forward';
    return 'Ready for a first step';
  }
}
