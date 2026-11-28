import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/reminder_policy.dart';

void main() {
  ReminderDecision decide({
    DateTime? now,
    String time = '20:00',
    bool tasks = true,
    bool journal = true,
    bool mood = true,
    int openTasks = 0,
    bool journalLogged = false,
    bool moodLogged = false,
    Set<ReminderCategory> sent = const {},
  }) {
    return ReminderPolicy.decide(
      now: now ?? DateTime(2026, 11, 20, 20, 30),
      reminderTime: time,
      tasksEnabled: tasks,
      journalEnabled: journal,
      moodEnabled: mood,
      openTasksDueSoon: openTasks,
      journalLogged: journalLogged,
      moodLogged: moodLogged,
      sentToday: sent,
    );
  }

  group('reminder schedule', () {
    test('parses valid HH:mm values', () {
      final time = ReminderTime.parse('07:05');
      expect(time.hour, 7);
      expect(time.minute, 5);
      expect(
        time.dueOn(DateTime(2026, 11, 20, 23)),
        DateTime(2026, 11, 20, 7, 5),
      );
    });

    test('falls back to 20:00 for invalid values instead of crashing', () {
      for (final raw in ['', '25:00', 'abc', '20', '12:99']) {
        final time = ReminderTime.parse(raw);
        expect(time.hour, 20, reason: raw);
        expect(time.minute, 0, reason: raw);
      }
    });
  });

  group('reminder decisions', () {
    test('stays silent before the chosen time', () {
      final decision = decide(
        now: DateTime(2026, 11, 20, 19, 59),
        time: '20:00',
        openTasks: 3,
      );
      expect(decision.shouldSend, isFalse);
      expect(decision.reason, 'before_time');
    });

    test('sends at or after the chosen time', () {
      final decision = decide(now: DateTime(2026, 11, 20, 20, 0), openTasks: 2);
      expect(decision.shouldSend, isTrue);
      expect(decision.category, ReminderCategory.tasks);
      expect(decision.body, contains('2 tasks'));
    });

    test('a sent task reminder falls through to journal', () {
      final decision = decide(openTasks: 2, sent: {ReminderCategory.tasks});
      expect(decision.category, ReminderCategory.journal);
    });

    test('completed activities are never nagged about', () {
      final decision = decide(openTasks: 0, journalLogged: true);
      expect(decision.category, ReminderCategory.mood);
    });

    test('sends nothing when every activity is done', () {
      final decision = decide(
        openTasks: 0,
        journalLogged: true,
        moodLogged: true,
      );
      expect(decision.shouldSend, isFalse);
      expect(decision.reason, 'nothing_to_remind');
    });

    test('once-per-day markers stop duplicate notifications', () {
      final decision = decide(
        openTasks: 1,
        sent: {
          ReminderCategory.tasks,
          ReminderCategory.journal,
          ReminderCategory.mood,
        },
      );
      expect(decision.shouldSend, isFalse);
      expect(decision.reason, 'already_sent');
    });

    test('disabled categories are respected independently', () {
      final noTasks = decide(tasks: false, openTasks: 4);
      expect(noTasks.category, ReminderCategory.journal);

      final onlyMood = decide(tasks: false, journal: false, openTasks: 4);
      expect(onlyMood.category, ReminderCategory.mood);

      final none = decide(tasks: false, journal: false, mood: false);
      expect(none.shouldSend, isFalse);
      expect(none.reason, 'all_disabled');
    });
  });
}
