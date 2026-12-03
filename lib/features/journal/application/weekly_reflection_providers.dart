import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/weekly_reflection_repository.dart';

final weeklyReflectionsProvider =
    StreamProvider<List<WeeklyReflection>>((ref) {
  return ref.watch(weeklyReflectionRepositoryProvider).watchAll();
});

final weeklyReflectionForWeekProvider =
    StreamProvider.family<WeeklyReflection?, DateTime>((ref, week) {
  return ref
      .watch(weeklyReflectionRepositoryProvider)
      .watchWeek(AppDate.startOfWeek(week));
});

class WeeklyReflectionEditorState {
  const WeeklyReflectionEditorState({
    required this.weekStart,
    required this.gratitude,
    required this.dailyLearning,
    required this.energyLevel,
    required this.guidedReflection,
    required this.reflection,
    required this.isSaving,
    required this.initialised,
    this.entryId,
    this.error,
  });

  WeeklyReflectionEditorState.blank(DateTime weekStart)
      : weekStart = AppDate.startOfWeek(weekStart),
        gratitude = '',
        dailyLearning = '',
        energyLevel = 3,
        guidedReflection = '',
        reflection = '',
        isSaving = false,
        initialised = false,
        entryId = null,
        error = null;

  final DateTime weekStart;
  final String gratitude;
  final String dailyLearning;
  final int energyLevel;
  final String guidedReflection;
  final String reflection;
  final bool isSaving;
  final bool initialised;
  final int? entryId;
  final String? error;

  bool get hasContent =>
      gratitude.trim().isNotEmpty ||
      dailyLearning.trim().isNotEmpty ||
      guidedReflection.trim().isNotEmpty ||
      reflection.trim().isNotEmpty;

  WeeklyReflectionEditorState copyWith({
    DateTime? weekStart,
    String? gratitude,
    String? dailyLearning,
    int? energyLevel,
    String? guidedReflection,
    String? reflection,
    bool? isSaving,
    bool? initialised,
    int? entryId,
    String? error,
    bool clearError = false,
  }) {
    return WeeklyReflectionEditorState(
      weekStart: weekStart ?? this.weekStart,
      gratitude: gratitude ?? this.gratitude,
      dailyLearning: dailyLearning ?? this.dailyLearning,
      energyLevel: energyLevel ?? this.energyLevel,
      guidedReflection: guidedReflection ?? this.guidedReflection,
      reflection: reflection ?? this.reflection,
      isSaving: isSaving ?? this.isSaving,
      initialised: initialised ?? this.initialised,
      entryId: entryId ?? this.entryId,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class WeeklyReflectionEditorController
    extends Notifier<WeeklyReflectionEditorState> {
  @override
  WeeklyReflectionEditorState build() =>
      WeeklyReflectionEditorState.blank(DateTime.now());

  void open({required DateTime weekStart, WeeklyReflection? existing}) {
    final date = AppDate.startOfWeek(weekStart);
    if (state.initialised && AppDate.isSameDay(state.weekStart, date)) return;
    state = WeeklyReflectionEditorState(
      weekStart: date,
      gratitude: existing?.gratitude ?? '',
      dailyLearning: existing?.dailyLearning ?? '',
      energyLevel: existing?.energyLevel ?? 3,
      guidedReflection: existing?.guidedReflection ?? '',
      reflection: existing?.reflection ?? '',
      isSaving: false,
      initialised: true,
      entryId: existing?.id,
    );
  }

  void setGratitude(String value) => state = state.copyWith(gratitude: value);
  void setDailyLearning(String value) =>
      state = state.copyWith(dailyLearning: value);
  void setEnergyLevel(int value) => state = state.copyWith(energyLevel: value);
  void setGuidedReflection(String value) =>
      state = state.copyWith(guidedReflection: value);
  void setReflection(String value) => state = state.copyWith(reflection: value);

  /// Removes the saved reflection for the open week and clears the editor.
  Future<void> delete() async {
    final id = state.entryId;
    if (id == null) return;
    await ref.read(weeklyReflectionRepositoryProvider).delete(id);
    state = WeeklyReflectionEditorState.blank(
      state.weekStart,
    ).copyWith(initialised: false);
  }

  Future<bool> save() async {
    if (!state.hasContent) {
      state = state.copyWith(error: 'Write at least one field.');
      return false;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(weeklyReflectionRepositoryProvider)
          .save(WeeklyReflectionDraft(
            weekStart: state.weekStart,
            gratitude: state.gratitude,
            dailyLearning: state.dailyLearning,
            energyLevel: state.energyLevel,
            guidedReflection: state.guidedReflection,
            reflection: state.reflection,
          ));
      state = state.copyWith(isSaving: false, initialised: false);
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isSaving: false, error: error.message);
      return false;
    }
  }
}

final weeklyReflectionEditorControllerProvider =
    NotifierProvider<WeeklyReflectionEditorController,
        WeeklyReflectionEditorState>(WeeklyReflectionEditorController.new);
