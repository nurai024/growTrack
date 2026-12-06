import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/achievements/presentation/achievements_screen.dart';
import '../../features/analytics/presentation/analytics_screen.dart';
import '../../features/authentication/application/session_controller.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/profile_screen.dart';
import '../../features/authentication/presentation/signup_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/goals/presentation/goals_screen.dart';
import '../../features/goals/presentation/long_term_goal_detail_screen.dart';
import '../../features/goals/presentation/long_term_goal_form_screen.dart';
import '../../features/goals/presentation/long_term_goals_screen.dart';
import '../../features/habits/presentation/habit_detail_screen.dart';
import '../../features/habits/presentation/habit_form_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/journal/presentation/journal_editor_screen.dart';
import '../../features/journal/presentation/journal_screen.dart';
import '../../features/journal/presentation/weekly_reflection_screen.dart';
import '../../features/journal/presentation/weekly_review_screen.dart';
import '../../features/mood/presentation/mood_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/planner/presentation/planner_screen.dart';
import '../../features/pomodoro/presentation/pomodoro_screen.dart';
import '../../features/productivity/presentation/productivity_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/settings/presentation/data_management_screen.dart';
import '../../features/settings/presentation/recently_deleted_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shell/presentation/app_shell.dart';
import '../../features/tasks/presentation/task_detail_screen.dart';
import '../../features/tasks/presentation/task_form_screen.dart';
import '../../features/tasks/presentation/task_list_screen.dart';
import '../theme/app_spacing.dart';
import '../utils/app_date.dart';
import 'routes.dart';

/// Bridges Riverpod session changes into go_router's refresh mechanism.
class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    _subscription = ref.listen<SessionState>(
      sessionProvider,
      (_, _) => notifyListeners(),
      fireImmediately: false,
    );
  }

  late final ProviderSubscription<SessionState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.dashboard,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final location = state.matchedLocation;
      final onOnboarding = location == Routes.onboarding;
      final onAuth = location == Routes.login || location == Routes.signup;

      if (!session.onboardingDone) {
        return onOnboarding ? null : Routes.onboarding;
      }
      if (!session.signedIn) {
        return onAuth ? null : Routes.login;
      }
      if (onOnboarding || onAuth) return Routes.dashboard;
      return null;
    },
    errorBuilder: (context, state) =>
        _RouteNotFound(path: state.uri.toString()),
    routes: [
      GoRoute(
        path: Routes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.dashboard,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.tasks,
                builder: (context, state) => const TaskListScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const TaskFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => TaskDetailScreen(
                      taskId: int.tryParse(state.pathParameters['id'] ?? ''),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (context, state) => TaskFormScreen(
                          taskId: int.tryParse(
                            state.pathParameters['id'] ?? '',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.analytics,
                builder: (context, state) => const AnalyticsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.journal,
                builder: (context, state) => const JournalScreen(),
                routes: [
                  // Literal routes must come before `:date`, otherwise
                  // `/journal/weekly` would be parsed as a day argument.
                  GoRoute(
                    path: 'weekly',
                    builder: (context, state) =>
                        const WeeklyReflectionScreen(),
                  ),
                  GoRoute(
                    path: ':date',
                    builder: (context, state) => JournalEditorScreen(
                      date:
                          AppDate.tryParseIsoDay(
                            state.pathParameters['date'] ?? '',
                          ) ??
                          AppDate.today(),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.productivity,
        builder: (context, state) => const ProductivityScreen(),
      ),
      GoRoute(
        path: Routes.mood,
        builder: (context, state) => const MoodScreen(),
      ),
      GoRoute(
        path: Routes.goals,
        builder: (context, state) => const GoalsScreen(),
      ),
      GoRoute(
        path: Routes.habits,
        builder: (context, state) => const HabitsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const HabitFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => HabitDetailScreen(
              habitId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) => HabitFormScreen(
                  habitId: int.tryParse(state.pathParameters['id'] ?? ''),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.longTermGoals,
        builder: (context, state) => const LongTermGoalsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const LongTermGoalFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => LongTermGoalDetailScreen(
              goalId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) => LongTermGoalFormScreen(
                  goalId: int.tryParse(state.pathParameters['id'] ?? ''),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: Routes.calendar,
        builder: (context, state) => const CalendarScreen(),
      ),
      GoRoute(
        path: Routes.weeklyReview,
        builder: (context, state) => const WeeklyReviewScreen(),
      ),
      GoRoute(
        path: Routes.achievements,
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: Routes.pomodoro,
        builder: (context, state) => const PomodoroScreen(),
      ),
      GoRoute(
        path: Routes.planner,
        builder: (context, state) => const PlannerScreen(),
      ),
      GoRoute(
        path: Routes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: Routes.search,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: Routes.dataManagement,
        builder: (context, state) => const DataManagementScreen(),
      ),
      GoRoute(
        path: Routes.recentlyDeleted,
        builder: (context, state) => const RecentlyDeletedScreen(),
      ),
    ],
  );
});

class _RouteNotFound extends StatelessWidget {
  const _RouteNotFound({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 48),
              const SizedBox(height: AppSpacing.md),
              Text(
                'No screen matches "$path".',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => context.go(Routes.dashboard),
                child: const Text('Back to dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
