import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/app_date.dart';

/// Emits the current calendar day and refreshes at midnight and whenever the
/// app returns to the foreground.
///
/// Every provider that answers "what is today?" watches this, so a session that
/// stays open overnight never keeps showing yesterday's tasks or statistics.
class DayTickController extends Notifier<DateTime> {
  Timer? _midnightTimer;

  @override
  DateTime build() {
    _scheduleMidnight();
    ref.onDispose(() {
      _midnightTimer?.cancel();
      _midnightTimer = null;
    });
    return AppDate.today();
  }

  /// Re-checks the date. Called when the app resumes, because the device clock
  /// may have crossed midnight (or a time zone) while the app was suspended.
  void refresh() {
    final today = AppDate.today();
    if (!AppDate.isSameDay(state, today)) {
      state = today;
    }
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    // One extra second avoids firing just before the date actually changes.
    final delay = nextMidnight.difference(now) + const Duration(seconds: 1);
    _midnightTimer = Timer(delay, () {
      state = AppDate.today();
      _scheduleMidnight();
    });
  }
}

final dayTickProvider = NotifierProvider<DayTickController, DateTime>(
  DayTickController.new,
);

/// The single source of truth for "today" used by providers and screens.
final todayProvider = Provider<DateTime>((ref) => ref.watch(dayTickProvider));
