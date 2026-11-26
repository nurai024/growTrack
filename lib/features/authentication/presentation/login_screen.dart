import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../application/session_controller.dart';
import 'widgets/auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(_username.text);
      // The router redirect reacts to the session change.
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
      title: 'Welcome back',
      subtitle: 'Continue your growth streak on this device.',
      footer: TextButton(
        onPressed: () => context.go(Routes.signup),
        child: const Text('No profile yet? Create one'),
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
            onSubmitted: (_) => _login(),
            decoration: const InputDecoration(
              hintText: 'Your local username',
              prefixIcon: Icon(Icons.person_outline_rounded),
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
            label: 'Continue',
            busy: _busy,
            onPressed: _login,
          ),
        ],
      ),
    );
  }
}
