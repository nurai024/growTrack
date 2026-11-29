import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Navigation helpers that make programmatic route changes idempotent.
///
/// Rapid double taps (or two widgets reacting to the same tap) used to push the
/// same location twice. go_router derives a page key from the matched location,
/// so the second push produced two pages with the same key and tripped
/// Navigator's debug-only duplicate page key assertion. A short per-path
/// debounce fixes the cause rather than hiding the assertion.
abstract final class AppNavigation {
  /// Ignore another navigation to the same location inside this window.
  static const Duration duplicateWindow = Duration(milliseconds: 600);

  static String? _lastPath;
  static DateTime? _lastRequestedAt;

  static void push(BuildContext context, String path) {
    if (!accept(path)) return;
    context.push(path);
  }

  static void go(BuildContext context, String path) {
    if (!accept(path)) return;
    context.go(path);
  }

  /// Whether a navigation request to [path] should be forwarded. Exposed so the
  /// debounce itself can be unit tested without a widget tree.
  @visibleForTesting
  static bool accept(String path) {
    final now = DateTime.now();
    final lastAt = _lastRequestedAt;
    final isDuplicate =
        _lastPath == path &&
        lastAt != null &&
        now.difference(lastAt) < duplicateWindow;
    if (isDuplicate) return false;
    _lastPath = path;
    _lastRequestedAt = now;
    return true;
  }

  @visibleForTesting
  static void reset() {
    _lastPath = null;
    _lastRequestedAt = null;
  }
}
