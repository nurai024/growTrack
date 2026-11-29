import 'package:drift/drift.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/minute_time.dart';
import '../database/app_database.dart';
import '../database/daos/schedule_dao.dart';

/// Planner time blocks with overlap validation and rescheduling.
class ScheduleRepository {
  ScheduleRepository(this._dao);

  final ScheduleDao _dao;

  /// Minimum block length that still reads clearly on the timeline.
  static const int minimumBlockMinutes = 5;

  static const int defaultDayStart = 7 * 60;
  static const int defaultDayEnd = 23 * 60;

  Stream<List<ScheduleBlock>> watchDay(DateTime day) => _dao.watchDay(day);

  Future<List<ScheduleBlock>> blocksOn(DateTime day) => _dao.blocksOn(day);

  Future<ScheduleBlock?> findById(int id) => _dao.findBlock(id);

  Future<int> addBlock({
    required DateTime day,
    required int startMinute,
    required int endMinute,
    required String title,
    ScheduleKind kind = ScheduleKind.task,
    int? taskId,
    String note = '',
    int reminderMinutes = -1,
  }) async {
    final cleanTitle = _validTitle(title);
    _validateRange(startMinute, endMinute);
    _validateReminder(reminderMinutes);
    await _ensureNoOverlap(
      day: day,
      start: startMinute,
      end: endMinute,
      title: cleanTitle,
    );
    final now = DateTime.now();
    return _dao.insertBlock(
      ScheduleBlocksCompanion.insert(
        date: _day(day),
        startMinute: startMinute,
        endMinute: endMinute,
        title: cleanTitle,
        kind: kind,
        taskId: Value(taskId),
        note: Value(note.trim()),
        reminderMinutes: Value(reminderMinutes),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> updateBlock({
    required int id,
    required DateTime day,
    required int startMinute,
    required int endMinute,
    required String title,
    required ScheduleKind kind,
    int? taskId,
    String note = '',
    int reminderMinutes = -1,
  }) async {
    final existing = await _dao.findBlock(id);
    if (existing == null) {
      throw const NotFoundException('That block no longer exists.');
    }
    final cleanTitle = _validTitle(title);
    _validateRange(startMinute, endMinute);
    _validateReminder(reminderMinutes);
    await _ensureNoOverlap(
      day: day,
      start: startMinute,
      end: endMinute,
      title: cleanTitle,
      excludeId: id,
    );
    final updated = await _dao.updateBlock(
      ScheduleBlocksCompanion(
        id: Value(id),
        date: Value(_day(day)),
        startMinute: Value(startMinute),
        endMinute: Value(endMinute),
        title: Value(cleanTitle),
        kind: Value(kind),
        taskId: Value(taskId),
        note: Value(note.trim()),
        reminderMinutes: Value(reminderMinutes),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (!updated) {
      throw const NotFoundException('That block no longer exists.');
    }
  }

  /// Moves a block to a new start time while keeping its duration. Used by the
  /// planner's reschedule action and by conflict recovery.
  Future<void> rescheduleBlock(int id, int newStartMinute) async {
    final existing = await _dao.findBlock(id);
    if (existing == null) {
      throw const NotFoundException('That block no longer exists.');
    }
    final duration = existing.endMinute - existing.startMinute;
    await updateBlock(
      id: id,
      day: existing.date,
      startMinute: newStartMinute,
      endMinute: newStartMinute + duration,
      title: existing.title,
      kind: existing.kind,
      taskId: existing.taskId,
      note: existing.note,
      reminderMinutes: existing.reminderMinutes,
    );
  }

  Future<void> deleteBlock(int id) => _dao.deleteBlock(id);

  /// First free gap of [durationMinutes] on [day], starting no earlier than
  /// [fromMinute]. Returns null when the visible day is full.
  Future<int?> nextFreeMinute({
    required DateTime day,
    required int durationMinutes,
    int fromMinute = defaultDayStart,
  }) async {
    final blocks = await _dao.blocksOn(day);
    var candidate = fromMinute.clamp(0, MinuteTime.minutesPerDay);
    for (final block in blocks) {
      if (block.endMinute <= candidate) continue;
      if (candidate + durationMinutes <= block.startMinute) return candidate;
      candidate = block.endMinute;
    }
    if (candidate + durationMinutes <= defaultDayEnd) return candidate;
    return null;
  }

  Future<void> _ensureNoOverlap({
    required DateTime day,
    required int start,
    required int end,
    required String title,
    int? excludeId,
  }) async {
    final conflicts = await _dao.overlapping(
      day: day,
      start: start,
      end: end,
      excludeId: excludeId,
    );
    if (conflicts.isEmpty) return;
    final conflict = conflicts.first;
    throw ScheduleConflictException(
      '"${conflict.title}" already runs '
      '${MinuteTime.formatRange(conflict.startMinute, conflict.endMinute)}. '
      'Move it or choose another time for "$title".',
      conflictingBlockId: conflict.id,
    );
  }

  static String _validTitle(String title) {
    final clean = title.trim();
    if (clean.isEmpty) {
      throw const ValidationException('Give the block a title.');
    }
    if (clean.length > 120) {
      throw const ValidationException(
        'Keep the block title under 120 characters.',
      );
    }
    return clean;
  }

  static void _validateRange(int start, int end) {
    if (start < 0 || start > MinuteTime.minutesPerDay) {
      throw const ValidationException('Start time is outside the day.');
    }
    if (end <= start) {
      throw const ValidationException('End time must be after the start time.');
    }
    if (end > MinuteTime.minutesPerDay) {
      throw const ValidationException('The block cannot end after midnight.');
    }
    if (end - start < minimumBlockMinutes) {
      throw const ValidationException('A block needs at least 5 minutes.');
    }
  }

  static void _validateReminder(int minutes) {
    const allowed = {-1, 0, 5, 10, 15, 30, 60};
    if (!allowed.contains(minutes)) {
      throw const ValidationException('Choose a valid reminder time.');
    }
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
