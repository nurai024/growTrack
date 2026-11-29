import '../utils/app_date.dart';

/// Single source of truth for every route in the app.
abstract final class Routes {
  static const onboarding = '/onboarding';
  static const login = '/auth/login';
  static const signup = '/auth/signup';

  static const dashboard = '/dashboard';
  static const tasks = '/tasks';
  static const analytics = '/analytics';
  static const journal = '/journal';
  static const settings = '/settings';

  static const taskNew = '/tasks/new';
  static String taskDetail(int id) => '/tasks/$id';
  static String taskEdit(int id) => '/tasks/$id/edit';

  /// Journal editor uses the ISO day as a path argument: `/journal/2026-11-26`.
  static String journalEntry(DateTime date) =>
      '/journal/${AppDate.isoDay(date)}';

  static const productivity = '/productivity';
  static const mood = '/mood';
  static const goals = '/goals';
  static const calendar = '/calendar';
  static const achievements = '/achievements';
  static const pomodoro = '/pomodoro';
  static const planner = '/planner';
  static const profile = '/profile';
}
