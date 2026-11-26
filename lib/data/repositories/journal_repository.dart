import '../../core/errors/app_exception.dart';
import '../database/app_database.dart';
import '../database/daos/journal_dao.dart';

/// Draft submitted by the journal editor.
class JournalDraft {
  const JournalDraft({
    required this.date,
    this.bestMoment = '',
    this.learned = '',
    this.thoughts = '',
    this.reflection = '',
  });

  final DateTime date;
  final String bestMoment;
  final String learned;
  final String thoughts;
  final String reflection;

  bool get isEmpty =>
      bestMoment.trim().isEmpty &&
      learned.trim().isEmpty &&
      thoughts.trim().isEmpty &&
      reflection.trim().isEmpty;
}

class JournalRepository {
  JournalRepository(this._dao);

  final JournalDao _dao;

  Stream<List<JournalEntry>> watchAll() => _dao.watchAll();

  Stream<JournalEntry?> watchDay(DateTime day) => _dao.watchForDay(day);

  Stream<JournalEntry?> watchEntry(int id) => _dao.watchById(id);

  Future<JournalEntry?> findDay(DateTime day) => _dao.findByDay(day);

  /// Saves the entry for its date. An entry with no content is rejected so the
  /// journal list never fills with blank rows.
  Future<int> saveEntry(JournalDraft draft) {
    if (draft.isEmpty) {
      throw const ValidationException(
        'Write at least one field before saving.',
      );
    }
    return _dao.upsert(
      day: draft.date,
      bestMoment: draft.bestMoment.trim(),
      learned: draft.learned.trim(),
      thoughts: draft.thoughts.trim(),
      reflection: draft.reflection.trim(),
    );
  }

  Future<void> deleteEntry(int id) => _dao.deleteEntry(id);
}
