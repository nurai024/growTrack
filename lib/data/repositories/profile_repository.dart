import '../../core/errors/app_exception.dart';
import '../database/app_database.dart';
import 'settings_repository.dart';

/// GrowTrack has no backend, so there is no real authentication.
///
/// What this repository implements is a **local profile**: a username stored on
/// the device. It is deliberately not presented as secure authentication - no
/// password is collected or stored, and anyone with access to the device's app
/// data can read it. The UI and README state this explicitly.
class ProfileRepository {
  ProfileRepository(this._settings);

  final SettingsRepository _settings;

  Stream<UserSetting?> watchProfile() => _settings.watchSettings();

  Future<UserSetting> currentProfile() => _settings.ensureRow();

  bool get isSignedIn => _settings.hasSignedInUser;

  String? get signedInUsername => _settings.signedInUsername;

  Future<void> signUp(String username) async {
    final name = _validate(username);
    await _settings.ensureRow();
    await _settings.setUsername(name);
    await _settings.setSignedInUser(name);
  }

  /// "Login" only verifies that this device already holds a profile with that
  /// name. There is no password to check because none is stored.
  Future<void> login(String username) async {
    final name = _validate(username);
    final profile = await _settings.ensureRow();
    if (profile.username.isEmpty) {
      throw const ValidationException(
        'No local profile yet. Create one with Sign up.',
      );
    }
    if (profile.username.toLowerCase() != name.toLowerCase()) {
      throw ValidationException(
        'This device has no profile named "$name".',
      );
    }
    await _settings.setSignedInUser(profile.username);
  }

  Future<void> updateUsername(String username) async {
    final name = _validate(username);
    await _settings.setUsername(name);
    await _settings.setSignedInUser(name);
  }

  Future<void> logout() => _settings.setSignedInUser(null);

  static String _validate(String value) {
    final name = value.trim();
    if (name.length < 3) {
      throw const ValidationException(
        'Username must be at least 3 characters.',
      );
    }
    if (name.length > 24) {
      throw const ValidationException('Username is too long.');
    }
    if (!RegExp(r'^[a-zA-Z0-9 _.-]+$').hasMatch(name)) {
      throw const ValidationException(
        'Use letters, numbers, spaces, dots or dashes only.',
      );
    }
    return name;
  }
}
