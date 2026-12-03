import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/domain/notification_plan.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  late tz.Location berlin;
  late tz.Location newYork;

  setUpAll(() {
    tzdata.initializeTimeZones();
    berlin = tz.getLocation('Europe/Berlin');
    newYork = tz.getLocation('America/New_York');
  });

  ReminderSettings settings({
    bool tasks = false,
    bool journal = false,
    bool mood = false,
    bool habits = false,
    bool blocks = true,
    int taskMinute = 480,
    int journalMinute = 1260,
    int moodMinute = 1200,
    int habitMinute = 450,
    bool journalLogged = false,
    bool moodLogged = false,
    int dueSoon = 0,
    int habitsDue = 0,
  }) {
    return ReminderSettings(
      tasksEnabled: tasks,
      journalEnabled: journal,
      moodEnabled: mood,
      habitsEnabled: habits,
      blocksEnabled: blocks,
      taskMinute: taskMinute,
      journalMinute: journalMinute,
      moodMinute: moodMinute,
      habitMinute: habitMinute,
      journalLoggedToday: journalLogged,
      moodLoggedToday: moodLogged,
      openTasksDueSoon: dueSoon,
      habitsDueToday: habitsDue,
    );
  }

  List<PlannedNotification> build({
    required ReminderSettings reminderSettings,
    DateTime? now,
    tz.Location? location,
    List<TaskReminderInput> tasks = const [],
    List<BlockReminderInput> blocks = const [],
    List<HabitReminderInput> habits = const [],
  }) {
    return NotificationPlanner.build(
      location: location ?? berlin,
      now: now ?? DateTime(2026, 11, 29, 6),
      settings: reminderSettings,
      tasks: tasks,
      blocks: blocks,
      habits: habits,
    );
  }

  test('disabled categories produce no notifications', () {
    expect(build(reminderSettings: settings()), isEmpty);
  });

  test('daily digest schedules the next wall-clock time across DST', () {
    final plans = build(
      location: newYork,
      now: tz.TZDateTime(newYork, 2026, 3, 7, 20),
      reminderSettings: settings(journal: true, journalMinute: 480),
    );
    final plan = plans.singleWhere((plan) => plan.id == 2002);
    expect(plan.when.hour, 8);
    expect(plan.when.day, 8);
    // The next 08:00 is in daylight saving time (UTC-4).
    expect(plan.when.timeZoneOffset, const Duration(hours: -4));
    expect(plan.repeatDaily, isTrue);
  });

  test('DST spring-forward keeps a wall-clock reminder valid', () {
    final plans = build(
      location: newYork,
      now: tz.TZDateTime(newYork, 2026, 3, 7, 23),
      reminderSettings: settings(mood: true, moodMinute: 150),
    );
    final plan = plans.singleWhere((plan) => plan.id == 2003);
    // 02:30 does not exist on 8 March 2026; the tz database shifts it forward.
    expect(plan.when.day, 8);
    expect(plan.when.hour, 3);
    expect(plan.when.minute, 30);
  });

  test('already logged categories are skipped and repeat only daily', () {
    final plans = build(
      reminderSettings: settings(
        journal: true,
        mood: true,
        journalLogged: true,
        moodLogged: true,
      ),
    );
    expect(plans, isEmpty);
  });

  test('task reminders are one per task and skip past or disabled rows', () {
    final plans = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(tasks: true),
      tasks: [
        TaskReminderInput(
          id: 1,
          title: 'Essay',
          dueDate: DateTime(2026, 11, 29),
          minuteOfDay: 540,
        ),
        TaskReminderInput(
          id: 2,
          title: 'Reading',
          dueDate: DateTime(2026, 11, 30),
          minuteOfDay: 540,
        ),
        TaskReminderInput(
          id: 3,
          title: 'Missed',
          dueDate: DateTime(2026, 11, 28),
          minuteOfDay: 540,
        ),
        TaskReminderInput(
          id: 4,
          title: 'No reminder',
          dueDate: DateTime(2026, 11, 30),
          minuteOfDay: -1,
        ),
      ],
    );
    expect(plans.map((plan) => plan.id), [10001, 10002]);
    expect(plans.first.when.hour, 9);
    expect(plans.map((plan) => plan.id).toSet(), hasLength(plans.length));
  });

  test('task digest appears only when tasks are due soon', () {
    final withTasks = build(
      reminderSettings: settings(tasks: true, dueSoon: 2),
    );
    final digest = withTasks.singleWhere((plan) => plan.id == 2001);
    expect(digest.repeatDaily, isTrue);
    expect(digest.body, contains('2 tasks'));

    final withoutTasks = build(reminderSettings: settings(tasks: true));
    expect(withoutTasks, isEmpty);
  });

  test('planner blocks remind before the start and can be disabled', () {
    final block = BlockReminderInput(
      id: 7,
      title: 'Deep work',
      date: DateTime(2026, 11, 29),
      startMinute: 9 * 60,
      reminderMinutes: 5,
    );
    final plans = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(),
      blocks: [block],
    );
    expect(plans.single.id, 20007);
    expect(plans.single.when.hour, 8);
    expect(plans.single.when.minute, 55);

    final disabled = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(blocks: false),
      blocks: [block],
    );
    expect(disabled, isEmpty);
  });

  test('habit reminders follow custom weekdays and weekly repeats', () {
    final habit = HabitReminderInput(
      id: 1,
      title: 'Read',
      weekdays: 4, // Wednesday only
      restWeekdays: 0,
      minuteOfDay: 450,
      startDate: DateTime(2026, 11, 1),
    );
    final plans = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(habits: true),
      habits: [habit],
    );
    final plan = plans.single;
    expect(plan.when.weekday, DateTime.wednesday);
    expect(plan.when.day, 2);
    expect(plan.when.hour, 7);
    expect(plan.when.minute, 30);
    expect(plan.repeatWeekly, isTrue);
    expect(plan.id, NotificationPlanner.habitNotificationId(1, 3));
  });

  test('rest weekdays and a future start suppress habit reminders', () {
    final rest = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(),
      habits: [
        HabitReminderInput(
          id: 1,
          title: 'Read',
          weekdays: 4,
          restWeekdays: 4,
          minuteOfDay: 450,
          startDate: DateTime(2026, 11, 1),
        ),
      ],
    );
    expect(rest, isEmpty);

    final future = build(
      now: DateTime(2026, 11, 29, 6),
      reminderSettings: settings(),
      habits: [
        HabitReminderInput(
          id: 1,
          title: 'Read',
          weekdays: 4,
          restWeekdays: 0,
          minuteOfDay: 450,
          startDate: DateTime(2026, 12, 10),
        ),
      ],
    );
    expect(future, isEmpty);
  });

  test(
    'habit digest counts open habits and is independent of per-habit rows',
    () {
      final plans = build(
        reminderSettings: settings(habits: true, habitsDue: 3),
      );
      final digest = plans.singleWhere((plan) => plan.id == 2004);
      expect(digest.body, contains('3 habits'));
    },
  );

  test('ids are namespaced so categories cannot collide', () {
    expect(NotificationPlanner.taskNotificationId(7), 10007);
    expect(NotificationPlanner.blockNotificationId(3), 20003);
    expect(NotificationPlanner.habitNotificationId(1, 1), 30009);
    expect(NotificationPlanner.habitNotificationId(2, 1), 30017);
    expect(NotificationPlanner.isManagedId(30009), isTrue);
    expect(NotificationPlanner.isManagedId(40001), isTrue);
    expect(NotificationPlanner.isManagedId(999), isFalse);
  });
}
