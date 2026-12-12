import '../utils/app_date.dart';

/// Single source of truth for every route in the app.
abstract final class Routes {
  static const onboarding = '/onboarding';
  static const login = '/auth/login';
  static const signup = '/auth/signup';

  static const dashboard = '/dashboard';
  static const growth = '/growth';
  static const tasks = '/tasks';
  static const analytics = '/analytics';
  static const journal = '/journal';
  static const weeklyReflection = '/journal/weekly';
  static const weeklyReview = '/weekly-review';
  static const settings = '/settings';
  static const search = '/search';
  static const recentlyDeleted = '/settings/recently-deleted';
  static const dataManagement = '/settings/data';

  static const taskNew = '/tasks/new';
  static String taskDetail(int id) => '/tasks/$id';
  static String taskEdit(int id) => '/tasks/$id/edit';

  /// Journal editor uses the ISO day as a path argument: `/journal/2026-11-26`.
  static String journalEntry(DateTime date) =>
      '/journal/${AppDate.isoDay(date)}';

  static const habits = '/habits';
  static const habitNew = '/habits/new';
  static String habitDetail(int id) => '/habits/$id';
  static String habitEdit(int id) => '/habits/$id/edit';

  static const longTermGoals = '/long-term-goals';
  static const goalNew = '/long-term-goals/new';
  static String goalDetail(int id) => '/long-term-goals/$id';
  static String goalEdit(int id) => '/long-term-goals/$id/edit';

  static const productivity = '/productivity';
  static const mood = '/mood';
  static const goals = '/goals';
  static const calendar = '/calendar';
  static const achievements = '/achievements';
  static const pomodoro = '/pomodoro';
  static const planner = '/planner';
  static const profile = '/profile';
}
