import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/mood_repository.dart';

final moodDaysProvider = StreamProvider<List<MoodDay>>(
  (ref) => ref.watch(moodRepositoryProvider).watchAll(),
);

final moodDayProvider = StreamProvider.family<MoodDay?, DateTime>(
  (ref, day) =>
      ref.watch(moodRepositoryProvider).watchDay(AppDate.dateOnly(day)),
);

final moodMonthProvider = StreamProvider.family<List<MoodDay>, DateTime>(
  (ref, month) => ref.watch(moodRepositoryProvider).watchMonth(month),
);

final moodStatisticsProvider = Provider<AsyncValue<MoodStatistics>>((ref) {
  return ref.watch(moodDaysProvider).whenData(MoodStatistics.from);
});

/// Mood choices for today, with save/remove actions.
class MoodController extends Notifier<MoodType?> {
  @override
  MoodType? build() => null;

  void select(MoodType mood) => state = mood;

  Future<bool> save({DateTime? day, String note = ''}) async {
    final mood = state;
    if (mood == null) return false;
    try {
      await ref.read(moodRepositoryProvider).saveMood(
            day: day ?? AppDate.today(),
            mood: mood,
            note: note,
          );
      return true;
    } on AppException {
      return false;
    }
  }

  Future<void> clear({DateTime? day}) async {
    await ref
        .read(moodRepositoryProvider)
        .deleteMood(day ?? AppDate.today());
    state = null;
  }
}

final moodControllerProvider =
    NotifierProvider<MoodController, MoodType?>(MoodController.new);
