import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/encouraging_labels.dart';

void main() {
  test('productivity labels never shame a low day', () {
    expect(EncouragingLabels.productivity(0), 'Ready when you are');
    expect(EncouragingLabels.productivity(20), 'Finding your rhythm');
    expect(EncouragingLabels.productivity(50), 'Steady momentum');
    expect(EncouragingLabels.productivity(70), 'Strong rhythm');
    expect(EncouragingLabels.productivity(95), 'Peak flow');
    expect(EncouragingLabels.productivity(double.nan), 'Ready when you are');
  });

  test('habit labels distinguish no data from low completion', () {
    expect(
      EncouragingLabels.habitCompletion(0, scheduledDays: 0),
      'Nothing scheduled yet',
    );
    expect(
      EncouragingLabels.habitCompletion(0, scheduledDays: 5),
      'A smaller version would help',
    );
    expect(
      EncouragingLabels.habitCompletion(1, scheduledDays: 5),
      'Almost automatic',
    );
  });

  test('journal and focus labels stay encouraging at zero', () {
    expect(
      EncouragingLabels.journalConsistency(0),
      'One line is enough to start',
    );
    expect(EncouragingLabels.focus(0), 'No focus time logged yet');
    expect(EncouragingLabels.focus(200), 'Solid focus time');
  });

  test('goal labels describe the real percentage', () {
    expect(EncouragingLabels.goalProgress(0), 'Ready for a first step');
    expect(EncouragingLabels.goalProgress(50), 'Halfway territory');
    expect(EncouragingLabels.goalProgress(100), 'Complete');
  });
}
