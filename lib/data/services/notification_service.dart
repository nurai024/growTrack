import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/constants/app_constants.dart';

/// Thin wrapper around flutter_local_notifications.
///
/// Used from the UI (permission request, immediate notifications) and from the
/// background isolate, so it must not depend on Riverpod or on any widget.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static final NotificationService instance = NotificationService();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialised = false;

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    AppConstants.notificationChannelId,
    AppConstants.notificationChannelName,
    channelDescription: 'Daily task, journal and mood reminders',
    importance: Importance.high,
    priority: Priority.high,
    styleInformation: BigTextStyleInformation(''),
  );

  Future<void> init() async {
    if (_initialised) return;
    // The plugin is Android-only in this project; guard host-side runs (tests)
    // so no platform channel is called on macOS or in the test binding.
    if (!Platform.isAndroid) {
      _initialised = true;
      return;
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.notificationChannelId,
        AppConstants.notificationChannelName,
        description: 'Daily task, journal and mood reminders',
        importance: Importance.high,
      ),
    );
    _initialised = true;
  }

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
}
