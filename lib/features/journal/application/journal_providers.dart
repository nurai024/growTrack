import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/database/app_database.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/journal_repository.dart';

final journalEntriesProvider = StreamProvider<List<JournalEntry>>(
  (ref) => ref.watch(journalRepositoryProvider).watchAll(),
);

final journalEntryForDayProvider =
    StreamProvider.family<JournalEntry?, DateTime>(
      (ref, day) =>
          ref.watch(journalRepositoryProvider).watchDay(AppDate.dateOnly(day)),
    );

class JournalEditorState {
  const JournalEditorState({
    required this.date,
    required this.bestMoment,
    required this.learned,
    required this.thoughts,
    required this.reflection,
    required this.isSaving,
    required this.initialised,
    this.gratitude = '',
    this.dailyLearning = '',
    this.energyLevel = 3,
    this.guidedReflection = '',
    this.entryId,
    this.error,
  });

  JournalEditorState.blank(DateTime date)
    : date = AppDate.dateOnly(date),
      bestMoment = '',
      learned = '',
      thoughts = '',
      reflection = '',
      gratitude = '',
      dailyLearning = '',
      energyLevel = 3,
      guidedReflection = '',
      isSaving = false,
      initialised = false,
      entryId = null,
      error = null;

  final DateTime date;
  final String bestMoment;
  final String learned;
  final String thoughts;
  final String reflection;
  final String gratitude;
  final String dailyLearning;
  final int energyLevel;
  final String guidedReflection;
  final bool isSaving;
  final bool initialised;
  final int? entryId;
  final String? error;

  bool get hasContent =>
      bestMoment.trim().isNotEmpty ||
      learned.trim().isNotEmpty ||
      thoughts.trim().isNotEmpty ||
      reflection.trim().isNotEmpty ||
      gratitude.trim().isNotEmpty ||
      dailyLearning.trim().isNotEmpty ||
      guidedReflection.trim().isNotEmpty;

  JournalEditorState copyWith({
    DateTime? date,
    String? bestMoment,
    String? learned,
    String? thoughts,
    String? reflection,
    String? gratitude,
    String? dailyLearning,
    int? energyLevel,
    String? guidedReflection,
    bool? isSaving,
    bool? initialised,
    int? entryId,
    String? error,
    bool clearError = false,
  }) {
    return JournalEditorState(
      date: date ?? this.date,
      bestMoment: bestMoment ?? this.bestMoment,
      learned: learned ?? this.learned,
      thoughts: thoughts ?? this.thoughts,
      reflection: reflection ?? this.reflection,
      gratitude: gratitude ?? this.gratitude,
      dailyLearning: dailyLearning ?? this.dailyLearning,
      energyLevel: energyLevel ?? this.energyLevel,
      guidedReflection: guidedReflection ?? this.guidedReflection,
      isSaving: isSaving ?? this.isSaving,
      initialised: initialised ?? this.initialised,
      entryId: entryId ?? this.entryId,
      error: clearError ? null : (error ?? this.error),
    );
  }

  /// Writes the enhanced fields and mirrors them onto the original `learned`
  /// and `reflection` columns. Older rows and reports read those columns, so
  /// mirroring keeps legacy data visible after the Stage 4 editor change.
  JournalDraft toDraft() => JournalDraft(
    date: date,
    bestMoment: bestMoment,
    learned: dailyLearning.isNotEmpty ? dailyLearning : learned,
    thoughts: thoughts,
    reflection: guidedReflection.isNotEmpty ? guidedReflection : reflection,
    gratitude: gratitude,
    dailyLearning: dailyLearning,
    energyLevel: energyLevel,
    guidedReflection: guidedReflection,
  );
}

class JournalEditorController extends Notifier<JournalEditorState> {
  @override
  JournalEditorState build() => JournalEditorState.blank(AppDate.today());

  void open({required DateTime day, JournalEntry? existing}) {
    final date = AppDate.dateOnly(day);
    if (state.initialised && AppDate.isSameDay(state.date, date)) return;
    state = JournalEditorState(
      date: date,
      bestMoment: existing?.bestMoment ?? '',
      learned: existing?.learned ?? '',
      thoughts: existing?.thoughts ?? '',
      reflection: existing?.reflection ?? '',
      gratitude: existing?.gratitude ?? '',
      // Entries written before Stage 4 only have `learned` / `reflection`.
      // Hydrating the enhanced fields from them means no old text is hidden.
      dailyLearning: (existing?.dailyLearning.isNotEmpty ?? false)
          ? existing!.dailyLearning
          : (existing?.learned ?? ''),
      energyLevel: existing?.energyLevel ?? 3,
      guidedReflection: (existing?.guidedReflection.isNotEmpty ?? false)
          ? existing!.guidedReflection
          : (existing?.reflection ?? ''),
      isSaving: false,
      initialised: true,
      entryId: existing?.id,
    );
  }

  void setBestMoment(String value) => state = state.copyWith(bestMoment: value);
  void setLearned(String value) => state = state.copyWith(learned: value);
  void setThoughts(String value) => state = state.copyWith(thoughts: value);
  void setReflection(String value) => state = state.copyWith(reflection: value);
  void setGratitude(String value) => state = state.copyWith(gratitude: value);
  void setDailyLearning(String value) =>
      state = state.copyWith(dailyLearning: value);
  void setEnergyLevel(int value) => state = state.copyWith(energyLevel: value);
  void setGuidedReflection(String value) =>
      state = state.copyWith(guidedReflection: value);

  Future<bool> save() async {
    if (!state.hasContent) {
      state = state.copyWith(error: 'Write at least one field.');
      return false;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final id = await ref
          .read(journalRepositoryProvider)
          .saveEntry(state.toDraft());
      state = state.copyWith(isSaving: false, entryId: id, initialised: false);
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isSaving: false, error: error.message);
      return false;
    }
  }

  Future<void> delete() async {
    final id = state.entryId;
    if (id == null) return;
    await ref.read(journalRepositoryProvider).deleteEntry(id);
    state = JournalEditorState.blank(state.date).copyWith(initialised: false);
  }
}

final journalEditorControllerProvider =
    NotifierProvider<JournalEditorController, JournalEditorState>(
      JournalEditorController.new,
    );
