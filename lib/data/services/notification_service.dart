import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_constants.dart';
import '../../domain/notification_plan.dart';

/// Thin wrapper around flutter_local_notifications.
///
/// Used from the UI, from the notification coordinator and from the background
/// isolate, so it must not depend on Riverpod or on any widget. All scheduled
/// times are converted to the device's IANA time zone, which keeps reminders at
/// the intended wall-clock time across DST changes.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static final NotificationService instance = NotificationService();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialised = false;
  bool _timezoneReady = false;

  static const String tasksChannel = 'growtrack_tasks';
  static const String plannerChannel = 'growtrack_planner';
  static const String habitsChannel = 'growtrack_habits';
  static const String focusChannel = 'growtrack_focus';

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    AppConstants.notificationChannelId,
    AppConstants.notificationChannelName,
    channelDescription: 'Daily task, journal and mood reminders',
    importance: Importance.high,
    priority: Priority.high,
    styleInformation: BigTextStyleInformation(''),
  );

  static AndroidNotificationDetails _detailsFor(NotificationGroup group) {
    final (id, name, description) = switch (group) {
      NotificationGroup.tasks => (
        tasksChannel,
        'Task reminders',
        'Individual task reminders and daily task digests',
      ),
      NotificationGroup.blocks => (
        plannerChannel,
        'Planner reminders',
        'Planned time-block reminders',
      ),
      NotificationGroup.habits => (
        habitsChannel,
        'Habit reminders',
        'Scheduled habit check-in reminders',
      ),
      NotificationGroup.focus => (
        focusChannel,
        'Focus timer',
        'Focus and break completion alerts',
      ),
      NotificationGroup.journal || NotificationGroup.mood => (
        AppConstants.notificationChannelId,
        AppConstants.notificationChannelName,
        'Daily task, journal and mood reminders',
      ),
    };
    return AndroidNotificationDetails(
      id,
      name,
      channelDescription: description,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(''),
    );
  }

  Future<void> init() async {
    if (_initialised) return;
    // The plugin is Android-only in this project; guard host-side runs (tests)
    // so no platform channel is called on macOS or in the test binding.
    if (!Platform.isAndroid) {
      _initialised = true;
      return;
    }
    await initializeTimezones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final group in NotificationGroup.values) {
      final details = _detailsFor(group);
      await androidPlugin?.createNotificationChannel(
        AndroidNotificationChannel(
          details.channelId,
          details.channelName,
          description: details.channelDescription,
          importance: Importance.high,
        ),
      );
    }
    _initialised = true;
  }

  /// Loads the IANA database and pins `tz.local` to the phone's zone. Called
  /// from the UI isolate and from the background isolate before scheduling.
  Future<void> initializeTimezones() async {
    if (_timezoneReady) return;
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // If the platform channel is unavailable, keep the package default
      // rather than crashing notification scheduling.
    }
    _timezoneReady = true;
  }

  tz.Location get location => tz.local;

  /// Android 13+ runtime permission. Returns true when allowed.
  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Used by the settings screen to show the real system state.
  Future<bool> areNotificationsEnabled() async {
    if (!Platform.isAndroid) return false;
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Android 12+ exact alarms. Without it, schedules fall back to inexact
  /// delivery instead of failing, and the settings screen reports the state.
  Future<bool> canScheduleExact() async {
    if (!Platform.isAndroid) return false;
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  Future<bool> requestExactAlarmsPermission() async {
    if (!Platform.isAndroid) return false;
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestExactAlarmsPermission() ?? false;
  }

  Future<void> showReminder({
    required String title,
    required String body,
    int id = 1001,
  }) async {
    await init();
    if (!Platform.isAndroid) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: _details),
    );
  }

  /// Schedules one notification, or a daily/weekly repeating one.
  ///
  /// [when] is interpreted in the local zone; the caller supplies a wall-clock
  /// time from [NotificationPlanner]. If exact-alarm access is unavailable the
  /// request is still accepted but Android may deliver it a little late.
  Future<void> scheduleAt({
    required int id,
    required NotificationGroup group,
    required String title,
    required String body,
    required DateTime when,
    bool repeatDaily = false,
    bool repeatWeekly = false,
  }) async {
    await init();
    if (!Platform.isAndroid) return;
    if (!repeatDaily && !repeatWeekly && !when.isAfter(DateTime.now())) {
      return;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: NotificationDetails(android: _detailsFor(group)),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: repeatDaily
          ? DateTimeComponents.time
          : repeatWeekly
          ? DateTimeComponents.dayOfWeekAndTime
          : null,
      payload: group.name,
    );
  }

  Future<void> cancel(int id) async {
    if (!Platform.isAndroid) return;
    await init();
    await _plugin.cancel(id: id);
  }

  Future<List<PendingNotificationRequest>> pending() async {
    if (!Platform.isAndroid) return const [];
    await init();
    return _plugin.pendingNotificationRequests();
  }

  Future<void> cancelAll() async {
    if (!Platform.isAndroid) return;
    await init();
    await _plugin.cancelAll();
  }
}
