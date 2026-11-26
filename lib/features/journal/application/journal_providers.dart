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
    this.entryId,
    this.error,
  });

  JournalEditorState.blank(DateTime date)
      : date = AppDate.dateOnly(date),
        bestMoment = '',
        learned = '',
        thoughts = '',
        reflection = '',
        isSaving = false,
        initialised = false,
        entryId = null,
        error = null;

  final DateTime date;
  final String bestMoment;
  final String learned;
  final String thoughts;
  final String reflection;
  final bool isSaving;
  final bool initialised;
  final int? entryId;
  final String? error;

  bool get hasContent =>
      bestMoment.trim().isNotEmpty ||
      learned.trim().isNotEmpty ||
      thoughts.trim().isNotEmpty ||
      reflection.trim().isNotEmpty;

  JournalEditorState copyWith({
    DateTime? date,
    String? bestMoment,
    String? learned,
    String? thoughts,
    String? reflection,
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
      isSaving: isSaving ?? this.isSaving,
      initialised: initialised ?? this.initialised,
      entryId: entryId ?? this.entryId,
      error: clearError ? null : (error ?? this.error),
    );
  }

  JournalDraft toDraft() => JournalDraft(
        date: date,
        bestMoment: bestMoment,
        learned: learned,
        thoughts: thoughts,
        reflection: reflection,
      );
}

class JournalEditorController extends Notifier<JournalEditorState> {
  @override
  JournalEditorState build() =>
      JournalEditorState.blank(AppDate.today());

  void open({required DateTime day, JournalEntry? existing}) {
    final date = AppDate.dateOnly(day);
    if (state.initialised && AppDate.isSameDay(state.date, date)) return;
    state = JournalEditorState(
      date: date,
      bestMoment: existing?.bestMoment ?? '',
      learned: existing?.learned ?? '',
      thoughts: existing?.thoughts ?? '',
      reflection: existing?.reflection ?? '',
      isSaving: false,
      initialised: true,
      entryId: existing?.id,
    );
  }

  void setBestMoment(String value) => state = state.copyWith(bestMoment: value);
  void setLearned(String value) => state = state.copyWith(learned: value);
  void setThoughts(String value) => state = state.copyWith(thoughts: value);
  void setReflection(String value) => state = state.copyWith(reflection: value);

  Future<bool> save() async {
    if (!state.hasContent) {
      state = state.copyWith(error: 'Write at least one field.');
      return false;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final id =
          await ref.read(journalRepositoryProvider).saveEntry(state.toDraft());
      state = state.copyWith(
        isSaving: false,
        entryId: id,
        initialised: false,
      );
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
    state = JournalEditorState.blank(state.date).copyWith(
      initialised: false,
    );
  }
}

final journalEditorControllerProvider =
    NotifierProvider<JournalEditorController, JournalEditorState>(
  JournalEditorController.new,
);
