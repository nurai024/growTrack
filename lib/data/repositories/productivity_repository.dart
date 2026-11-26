import '../../core/errors/app_exception.dart';
import '../../core/utils/app_date.dart';
import '../../domain/productivity_calculator.dart';
import '../database/app_database.dart';
import '../database/daos/productivity_dao.dart';

/// A single tracked day with its derived percentages.
class ProductivityDay {
  const ProductivityDay({
    required this.date,
    required this.usefulHours,
    required this.unproductiveHours,
    this.note = '',
  });

  final DateTime date;
  final double usefulHours;
  final double unproductiveHours;
  final String note;

  double get totalHours => usefulHours + unproductiveHours;

  double get percentage => ProductivityCalculator.percentage(
        usefulHours: usefulHours,
        unproductiveHours: unproductiveHours,
      );

  bool get isTracked => totalHours > 0;

  ProductivityDay copyWith({
    double? usefulHours,
    double? unproductiveHours,
    String? note,
  }) {
    return ProductivityDay(
      date: date,
      usefulHours: usefulHours ?? this.usefulHours,
      unproductiveHours: unproductiveHours ?? this.unproductiveHours,
      note: note ?? this.note,
    );
  }
}

class ProductivityRepository {
  ProductivityRepository(this._dao);

  final ProductivityDao _dao;

  Stream<List<ProductivityDay>> watchAll() => _dao.watchAll().map(
        (records) => records
            .map(
              (record) => ProductivityDay(
                date: record.date,
                usefulHours: record.usefulHours,
                unproductiveHours: record.unproductiveHours,
                note: record.note,
              ),
            )
            .toList(),
      );

  Stream<ProductivityDay?> watchDay(DateTime day) =>
      _dao.watchForDay(day).map((record) => record == null ? null : _toDay(record));

  Future<ProductivityDay?> findDay(DateTime day) async {
    final record = await _dao.findByDay(day);
    return record == null ? null : _toDay(record);
  }

  /// Percentages keyed by date, used by charts, streaks and insights.
  Stream<Map<DateTime, double>> watchPercentages() =>
      watchAll().map((days) => dayPercentages(days));

  static Map<DateTime, double> dayPercentages(List<ProductivityDay> days) {
    return {
      for (final day in days)
        if (day.isTracked) AppDate.dateOnly(day.date): day.percentage,
    };
  }

  Future<void> saveDay({
    required DateTime day,
    required double usefulHours,
    required double unproductiveHours,
    String note = '',
  }) async {
    _validateHours('Useful hours', usefulHours);
    _validateHours('Unproductive hours', unproductiveHours);
    final total = usefulHours + unproductiveHours;
    if (total > 24) {
      throw const ValidationException(
        'A day cannot have more than 24 tracked hours.',
      );
    }
    await _dao.saveForDay(
      day: day,
      usefulHours: usefulHours,
      unproductiveHours: unproductiveHours,
      note: note.trim(),
    );
  }

  Future<void> deleteDay(DateTime day) => _dao.deleteForDay(day);

  static void _validateHours(String label, double value) {
    if (value.isNaN || value.isInfinite) {
      throw ValidationException('$label must be a number.');
    }
    if (value < 0) {
      throw ValidationException('$label cannot be negative.');
    }
    if (value > 24) {
      throw ValidationException('$label cannot exceed 24 hours.');
    }
  }

  ProductivityDay _toDay(ProductivityRecord record) => ProductivityDay(
        date: record.date,
        usefulHours: record.usefulHours,
        unproductiveHours: record.unproductiveHours,
        note: record.note,
      );
}
