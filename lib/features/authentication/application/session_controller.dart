import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/di_providers.dart';

/// Startup gating state for onboarding and the local profile.
class SessionState {
  const SessionState({
    required this.onboardingDone,
    required this.signedIn,
    this.username,
  });

  final bool onboardingDone;
  final bool signedIn;
  final String? username;

  bool get needsOnboarding => !onboardingDone;
  bool get needsProfile => onboardingDone && !signedIn;
}

/// Owns onboarding + local session state. Persistence is delegated to
/// [ProfileRepository] and SharedPreferences, never done in a widget.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    // Synchronous SharedPreferences reads keep the first frame free of spinners.
    final profile = ref.watch(profileRepositoryProvider);
    final settings = ref.watch(settingsRepositoryProvider);
    return SessionState(
      onboardingDone: settings.onboardingDone,
      signedIn: profile.isSignedIn,
      username: profile.signedInUsername,
    );
  }

  Future<void> completeOnboarding({bool skipped = false}) async {
    await ref.read(settingsRepositoryProvider).setOnboardingDone(true);
    state = SessionState(
      onboardingDone: true,
      signedIn: state.signedIn,
      username: state.username,
    );
    if (skipped) return;
    await ref.read(notificationServiceProvider).requestPermission();
  }

  Future<void> signUp(String username) async {
    final profile = ref.read(profileRepositoryProvider);
    await profile.signUp(username);
    await ref
        .read(settingsRepositoryProvider)
        .setOnboardingDone(true);
    state = SessionState(
      onboardingDone: true,
      signedIn: true,
      username: username.trim(),
    );
  }

  Future<void> login(String username) async {
    await ref.read(profileRepositoryProvider).login(username);
    state = SessionState(
      onboardingDone: true,
      signedIn: true,
      username: ref.read(profileRepositoryProvider).signedInUsername,
    );
  }

  Future<void> updateUsername(String username) async {
    await ref.read(profileRepositoryProvider).updateUsername(username);
    state = SessionState(
      onboardingDone: true,
      signedIn: true,
      username: username.trim(),
    );
  }

  Future<void> logout() async {
    await ref.read(profileRepositoryProvider).logout();
    state = SessionState(
      onboardingDone: state.onboardingDone,
      signedIn: false,
    );
  }
}

final sessionProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);
