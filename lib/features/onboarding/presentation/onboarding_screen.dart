import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../authentication/application/session_controller.dart';
import '../../../shared/widgets/glass_card.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
}

const List<_OnboardingPage> _pages = [
  _OnboardingPage(
    icon: Icons.timelapse_rounded,
    title: 'Measure your real progress',
    description:
        'Log useful and unproductive hours, and watch your productivity '
        'percentage build day by day.',
    accent: AppPalette.purple,
  ),
  _OnboardingPage(
    icon: Icons.local_fire_department_rounded,
    title: 'Build momentum that lasts',
    description:
        'Streaks, daily goals and achievements keep the small habits visible '
        'so you keep showing up.',
    accent: AppPalette.cyan,
  ),
  _OnboardingPage(
    icon: Icons.auto_stories_rounded,
    title: 'Reflect and grow',
    description:
        'Capture your memorable moment of the day, track your mood and review '
        'honest monthly analytics.',
    accent: AppPalette.blue,
  ),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skipped = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref
        .read(sessionProvider.notifier)
        .completeOnboarding(skipped: skipped);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final page = _pages[_index];
    final isLast = _index == _pages.length - 1;

    return Scaffold(
      body: GrowBackground(
        intensity: 1.4,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy ? null : () => _finish(skipped: true),
                    child: const Text('Skip'),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (value) => setState(() => _index = value),
                    itemBuilder: (context, index) => _PageContent(
                      page: _pages[index],
                      active: index == _index,
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_pages.length, (dot) {
                    final active = dot == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      height: 8,
                      width: active ? 26 : 8,
                      decoration: BoxDecoration(
                        color: active
                            ? page.accent
                            : theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusPill,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: page.accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _busy
                        ? null
                        : () {
                            if (isLast) {
                              _finish();
                              return;
                            }
                            _controller.nextPage(
                              duration: const Duration(milliseconds: 340),
                              curve: Curves.easeOutCubic,
                            );
                          },
                    child: Text(isLast ? 'Get started' : 'Continue'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  AppConstants.tagline,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PageContent extends StatelessWidget {
  const _PageContent({required this.page, required this.active});

  final _OnboardingPage page;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(page.title),
      tween: Tween(begin: 0, end: active ? 1 : 0.85),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 24),
            child: child,
          ),
        );
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 190,
            width: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  page.accent.withValues(alpha: 0.32),
                  page.accent.withValues(alpha: 0.06),
                ],
              ),
              border: Border.all(
                color: page.accent.withValues(alpha: 0.35),
              ),
            ),
            child: Icon(page.icon, size: 78, color: page.accent),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              page.description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
