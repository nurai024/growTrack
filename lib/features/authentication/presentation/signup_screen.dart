import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../application/session_controller.dart';
import 'widgets/auth_layout.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _username = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).signUp(_username.text);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = messageFor(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthLayout(
      title: 'Create your profile',
      subtitle: 'One username is all GrowTrack needs to personalise the app.',
      footer: TextButton(
        onPressed: () => AppNavigation.go(context, Routes.login),
        child: const Text('I already have a profile'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Username', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _username,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            onSubmitted: (_) => _signUp(),
            decoration: const InputDecoration(
              hintText: '3-24 characters',
              prefixIcon: Icon(Icons.person_add_alt_1_outlined),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          GradientButton(
            label: 'Start growing',
            busy: _busy,
            onPressed: _signUp,
          ),
        ],
      ),
    );
  }
}
