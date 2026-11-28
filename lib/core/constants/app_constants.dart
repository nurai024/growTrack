/// Central place for values that define application behaviour.
abstract final class AppConstants {
  static const String appName = 'GrowTrack';
  static const String tagline = 'Small steps. Real growth.';

  /// A day counts as "productive" at or above this percentage.
  static const double productiveDayThreshold = 60;

  /// Quote API (public, no API key required).
  static const String quoteBaseUrl = 'https://dummyjson.com';

  // SharedPreferences keys.
  static const String prefOnboardingDone = 'onboarding_done';
  static const String prefThemeMode = 'theme_mode';
  static const String prefSignedInUser = 'signed_in_user';
  static const String prefCachedQuote = 'cached_daily_quote';
  static const String prefLastNotificationDate = 'last_notification_date';
  static const String prefStatResetAt = 'stats_reset_at';

  /// Per-category "reminder sent on a date" key. Independent categories stop one
  /// notification from suppressing the others and prevent duplicates.
  static String reminderSentKey(String category) => 'reminder_sent_$category';

  // Workmanager.
  static const String dailyReminderTask = 'growtrack-daily-reminder';
  static const String backgroundSyncTask = 'growtrack-background-sync';
  static const String notificationChannelId = 'growtrack_daily';
  static const String notificationChannelName = 'Daily growth reminders';

  // Default target hours per goal type.
  static const Map<String, double> defaultGoalTargets = {
    'Study': 2,
    'Workout': 1,
    'Reading': 0.5,
    'Personal': 1,
  };

  static const double maxHoursPerDay = 24;
}
