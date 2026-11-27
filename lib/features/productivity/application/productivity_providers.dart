import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/productivity_repository.dart';
import '../../../domain/level_system.dart';
import '../../../domain/productivity_calculator.dart';

/// Injectable clock so summaries can be tested deterministically.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final productivityDaysProvider = StreamProvider<List<ProductivityDay>>(
  (ref) => ref.watch(productivityRepositoryProvider).watchAll(),
);

final percentagesProvider = StreamProvider<Map<DateTime, double>>(
  (ref) => ref.watch(productivityRepositoryProvider).watchPercentages(),
);

final productivityDayProvider =
    StreamProvider.family<ProductivityDay?, DateTime>(
      (ref, day) => ref
          .watch(productivityRepositoryProvider)
          .watchDay(AppDate.dateOnly(day)),
    );

/// Aggregated numbers for the productivity screen and dashboard.
class ProductivitySummary {
  const ProductivitySummary({
    required this.today,
    required this.todayPercentage,
    required this.level,
    required this.weekAverage,
    required this.monthAverage,
    required this.previousMonthAverage,
    required this.usefulHoursToday,
    required this.totalUsefulHours,
    required this.totalUnproductiveHours,
    required this.trackedDays,
    required this.month,
  });

  final ProductivityDay? today;
  final double todayPercentage;
  final ProductivityLevel level;
  final double weekAverage;
  final double monthAverage;
  final double previousMonthAverage;
  final double usefulHoursToday;
  final double totalUsefulHours;
  final double totalUnproductiveHours;
  final int trackedDays;
  final DateTime month;

  double get monthGrowth => ProductivityCalculator.growth(
    current: monthAverage,
    previous: previousMonthAverage,
  );

  static ProductivitySummary from(List<ProductivityDay> days, DateTime now) {
    final reference = AppDate.dateOnly(now);
    final percentages = ProductivityRepository.dayPercentages(days);
    final previousMonth = DateTime(reference.year, reference.month - 1);

    ProductivityDay? today;
    for (final day in days) {
      if (AppDate.isSameDay(day.date, reference)) today = day;
    }

    final month = AppDate.startOfMonth(reference);
    final monthDays = days.where((day) => AppDate.isSameMonth(day.date, month));

    return ProductivitySummary(
      today: today,
      todayPercentage: today?.percentage ?? 0,
      level: ProductivityLevel.forPercentage(today?.percentage ?? 0),
      weekAverage: ProductivityCalculator.averageForWeek(
        percentages,
        reference,
      ),
      monthAverage: ProductivityCalculator.averageForMonth(percentages, month),
      previousMonthAverage: ProductivityCalculator.averageForMonth(
        percentages,
        previousMonth,
      ),
      usefulHoursToday: today?.usefulHours ?? 0,
      totalUsefulHours: days.fold<double>(
        0,
        (sum, day) => sum + day.usefulHours,
      ),
      totalUnproductiveHours: days.fold<double>(
        0,
        (sum, day) => sum + day.unproductiveHours,
      ),
      trackedDays: monthDays.where((day) => day.isTracked).length,
      month: month,
    );
  }
}

final productivitySummaryProvider = Provider<AsyncValue<ProductivitySummary>>((
  ref,
) {
  final now = ref.watch(clockProvider)();
  return ref
      .watch(productivityDaysProvider)
      .whenData((days) => ProductivitySummary.from(days, now));
});

/// Month series for charts, built from stored percentages only.
final productivityMonthSeriesProvider =
    Provider.family<AsyncValue<List<DailyMetric>>, DateTime>((ref, month) {
      final percentages = ref.watch(percentagesProvider);
      return percentages.whenData(
        (map) => ProductivityCalculator.monthSeries(map, month),
      );
    });

class ProductivityFormState {
  const ProductivityFormState({
    required this.date,
    required this.usefulHours,
    required this.unproductiveHours,
    required this.note,
    required this.isSaving,
    this.error,
  });

  final DateTime date;
  final double usefulHours;
  final double unproductiveHours;
  final String note;
  final bool isSaving;
  final String? error;

  double get percentage => ProductivityCalculator.percentage(
    usefulHours: usefulHours,
    unproductiveHours: unproductiveHours,
  );

  double get totalHours => usefulHours + unproductiveHours;

  ProductivityFormState copyWith({
    DateTime? date,
    double? usefulHours,
    double? unproductiveHours,
    String? note,
    bool? isSaving,
    String? error,
    bool clearError = false,
  }) {
    return ProductivityFormState(
      date: date ?? this.date,
      usefulHours: usefulHours ?? this.usefulHours,
      unproductiveHours: unproductiveHours ?? this.unproductiveHours,
      note: note ?? this.note,
      isSaving: isSaving ?? this.isSaving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Owns the tracker form. Hours are validated in the repository; this class
/// only reports the failure to the UI.
class ProductivityController extends Notifier<ProductivityFormState> {
  @override
  ProductivityFormState build() => ProductivityFormState(
    date: AppDate.today(),
    usefulHours: 0,
    unproductiveHours: 0,
    note: '',
    isSaving: false,
  );

  void open({required DateTime day, ProductivityDay? existing}) {
    state = ProductivityFormState(
      date: AppDate.dateOnly(day),
      usefulHours: existing?.usefulHours ?? 0,
      unproductiveHours: existing?.unproductiveHours ?? 0,
      note: existing?.note ?? '',
      isSaving: false,
    );
  }

  void setUseful(double value) =>
      state = state.copyWith(usefulHours: value, clearError: true);

  void setUnproductive(double value) =>
      state = state.copyWith(unproductiveHours: value, clearError: true);

  void setNote(String value) => state = state.copyWith(note: value);

  void setDate(DateTime value) => state = state.copyWith(date: value);

  Future<bool> save() async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(productivityRepositoryProvider)
          .saveDay(
            day: state.date,
            usefulHours: state.usefulHours,
            unproductiveHours: state.unproductiveHours,
            note: state.note,
          );
      state = state.copyWith(isSaving: false);
      return true;
    } on AppException catch (error) {
      state = state.copyWith(isSaving: false, error: error.message);
      return false;
    }
  }

  Future<void> delete() async {
    await ref.read(productivityRepositoryProvider).deleteDay(state.date);
    state = state.copyWith(usefulHours: 0, unproductiveHours: 0, note: '');
  }
}

final productivityControllerProvider =
    NotifierProvider<ProductivityController, ProductivityFormState>(
      ProductivityController.new,
    );
