import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/repositories/habit_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';
import 'package:growtrack/data/services/notification_coordinator.dart';
import 'package:growtrack/data/services/notification_service.dart';
import 'package:growtrack/domain/notification_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeNotificationService implements NotificationService {
  bool enabled = true;
  final Map<int, DateTime> scheduled = {};
  final List<int> cancelled = [];
  final List<int> scheduleCalls = [];

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<void> initializeTimezones() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
  }

  @override
  tz.Location get location => tz.getLocation('Europe/Berlin');

  @override
  Future<void> scheduleAt({
    required int id,
    required NotificationGroup group,
    required String title,
    required String body,
    required DateTime when,
    bool repeatDaily = false,
    bool repeatWeekly = false,
  }) async {
    scheduled[id] = when;
    scheduleCalls.add(id);
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase database;
  late _FakeNotificationService service;
  late NotificationCoordinator coordinator;
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    service = _FakeNotificationService();
    coordinator = NotificationCoordinator(
      database: database,
      service: service,
      preferences: preferences,
    );
  });

  tearDown(() async => database.close());

  test('schedules a task reminder once, even when synced twice', () async {
    final tasks = TaskRepository(database.taskDao);
    await tasks.createTask(
      title: 'Hand in essay',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      dueDate: AppDate.addDays(AppDate.today(), 1),
      reminderMinutes: 9 * 60,
    );

    await coordinator.sync();
    await coordinator.sync();

    expect(service.scheduled.keys, contains(10001));
    // Each id is scheduled exactly once per sync, so a repeated sync replaces
    // the same OS request instead of stacking duplicates.
    expect(service.scheduleCalls.where((id) => id == 10001), hasLength(2));
    expect(service.scheduled.keys.toSet(), hasLength(service.scheduled.length));
  });

  test('completing a task cancels its reminder on the next sync', () async {
    final tasks = TaskRepository(database.taskDao);
    final id = await tasks.createTask(
      title: 'Hand in essay',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      dueDate: AppDate.addDays(AppDate.today(), 1),
      reminderMinutes: 9 * 60,
    );
    await coordinator.sync();
    expect(service.scheduled, contains(10001));

    await tasks.toggleCompleted(id, true);
    await coordinator.sync();

    expect(service.cancelled, contains(10001));
    expect(service.scheduled, isNot(contains(10001)));
  });

  test('deleting a habit cancels its weekly reminders', () async {
    final habits = HabitRepository(database.habitDao);
    final id = await habits.createHabit(
      title: 'Read',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
      reminderEnabled: true,
      reminderMinutes: 450,
    );
    await coordinator.sync();
    final habitIds = service.scheduled.keys
        .where((id) => id >= 30000 && id < 40000)
        .toList();
    expect(habitIds, isNotEmpty);

    await habits.deleteHabit(id);
    await coordinator.sync();

    for (final notificationId in habitIds) {
      expect(service.cancelled, contains(notificationId));
      expect(service.scheduled, isNot(contains(notificationId)));
    }
  });

  test('disabling notifications cancels every managed reminder', () async {
    final tasks = TaskRepository(database.taskDao);
    await tasks.createTask(
      title: 'Hand in essay',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      dueDate: AppDate.addDays(AppDate.today(), 1),
      reminderMinutes: 9 * 60,
    );
    await coordinator.sync();
    expect(service.scheduled, isNotEmpty);

    service.enabled = false;
    await coordinator.sync();

    expect(service.scheduled, isEmpty);
    expect(service.cancelled, isNotEmpty);
  });

  test('turning off the habit switch cancels habit reminders', () async {
    final habits = HabitRepository(database.habitDao);
    await habits.createHabit(
      title: 'Read',
      scheduleKind: HabitScheduleKind.daily,
      weekdays: 127,
      kind: HabitKind.checkbox,
      reminderEnabled: true,
      reminderMinutes: 450,
    );
    await coordinator.sync();
    final habitIds = service.scheduled.keys
        .where((id) => id >= 30000 && id < 40000)
        .toList();
    expect(habitIds, isNotEmpty);

    await database.settingsDao.setReminders(habits: false);
    await coordinator.sync();

    for (final notificationId in habitIds) {
      expect(service.cancelled, contains(notificationId));
      expect(service.scheduled, isNot(contains(notificationId)));
    }
  });

  test('removing a category switch cancels only that category', () async {
    final tasks = TaskRepository(database.taskDao);
    await tasks.createTask(
      title: 'Hand in essay',
      category: TaskCategory.study,
      priority: TaskPriority.high,
      dueDate: AppDate.addDays(AppDate.today(), 1),
      reminderMinutes: 9 * 60,
    );
    await coordinator.sync();

    await database.settingsDao.setReminders(tasks: false);
    await coordinator.sync();

    expect(service.cancelled, contains(10001));
    expect(service.scheduled, isNot(contains(10001)));
    // Journal and mood kept their independent schedules.
    expect(service.scheduled, contains(2002));
    expect(service.scheduled, contains(2003));
  });
}
