import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/providers/clock_providers.dart';
import '../../../core/utils/app_date.dart';
import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/productivity_repository.dart';
import '../../../domain/level_system.dart';
import '../../../domain/productivity_calculator.dart';

/// Injectable clock so summaries can be tested deterministically. It follows
/// the shared day tick, which means summaries roll over at midnight instead of
/// freezing on the day the app was opened.
final clockProvider = Provider<DateTime Function()>((ref) {
  final today = ref.watch(todayProvider);
  return () => today;
});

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

  /// Null when the previous month has no data, so the UI can avoid inventing
  /// a percentage from a zero baseline.
  double? get monthGrowth => ProductivityCalculator.growth(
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
    required this.usefulInput,
    required this.unproductiveInput,
    required this.note,
    required this.isSaving,
    this.usefulError,
    this.unproductiveError,
    this.error,
  });

  final DateTime date;

  /// Raw text exactly as typed, so an empty field can be distinguished from a
  /// deliberate zero and unparseable input is never silently saved as 0.
  final String usefulInput;
  final String unproductiveInput;
  final String note;
  final bool isSaving;
  final String? usefulError;
  final String? unproductiveError;
  final String? error;

  double get usefulHours => parseHours(usefulInput) ?? 0;

  double get unproductiveHours => parseHours(unproductiveInput) ?? 0;

  double get percentage => ProductivityCalculator.percentage(
    usefulHours: usefulHours,
    unproductiveHours: unproductiveHours,
  );

  double get totalHours => usefulHours + unproductiveHours;

  ProductivityFormState copyWith({
    DateTime? date,
    String? usefulInput,
    String? unproductiveInput,
    String? note,
    bool? isSaving,
    String? usefulError,
    String? unproductiveError,
    String? error,
    bool clearFieldErrors = false,
    bool clearError = false,
  }) {
    return ProductivityFormState(
      date: date ?? this.date,
      usefulInput: usefulInput ?? this.usefulInput,
      unproductiveInput: unproductiveInput ?? this.unproductiveInput,
      note: note ?? this.note,
      isSaving: isSaving ?? this.isSaving,
      usefulError: clearFieldErrors
          ? usefulError
          : (usefulError ?? this.usefulError),
      unproductiveError: clearFieldErrors
          ? unproductiveError
          : (unproductiveError ?? this.unproductiveError),
      error: clearError ? null : (error ?? this.error),
    );
  }

  /// Empty input is "not provided" (null); non-numeric input is invalid and
  /// reported separately by [inputError].
  static double? parseHours(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  static String? inputError(String raw) {
    if (raw.trim().isEmpty) return null;
    final value = parseHours(raw);
    if (value == null) return 'Enter a number';
    if (value.isNaN || value.isInfinite || value < 0) {
      return 'Must be 0 or more';
    }
    if (value > 24) return 'Max 24 hours';
    return null;
  }
}

/// Owns the tracker form and performs user-facing validation before the
/// repository is called. The repository still validates independently.
class ProductivityController extends Notifier<ProductivityFormState> {
  @override
  ProductivityFormState build() => ProductivityFormState(
    date: AppDate.today(),
    usefulInput: '',
    unproductiveInput: '',
    note: '',
    isSaving: false,
  );

  void open({required DateTime day, ProductivityDay? existing}) {
    state = ProductivityFormState(
      date: AppDate.dateOnly(day),
      usefulInput: existing == null ? '' : _format(existing.usefulHours),
      unproductiveInput: existing == null
          ? ''
          : _format(existing.unproductiveHours),
      note: existing?.note ?? '',
      isSaving: false,
    );
  }

  void setUsefulInput(String value) => state = state.copyWith(
    usefulInput: value,
    usefulError: ProductivityFormState.inputError(value),
    clearFieldErrors: true,
    clearError: true,
  );

  void setUnproductiveInput(String value) => state = state.copyWith(
    unproductiveInput: value,
    unproductiveError: ProductivityFormState.inputError(value),
    clearFieldErrors: true,
    clearError: true,
  );

  void setNote(String value) => state = state.copyWith(note: value);

  void setDate(DateTime value) => state = state.copyWith(date: value);

  Future<bool> save() async {
    if (state.isSaving) return false;

    final usefulError = ProductivityFormState.inputError(state.usefulInput);
    final unproductiveError = ProductivityFormState.inputError(
      state.unproductiveInput,
    );
    if (usefulError != null || unproductiveError != null) {
      state = state.copyWith(
        usefulError: usefulError,
        unproductiveError: unproductiveError,
        clearFieldErrors: true,
        error: 'Fix the highlighted fields before saving.',
      );
      return false;
    }

    final useful = ProductivityFormState.parseHours(state.usefulInput);
    final unproductive = ProductivityFormState.parseHours(
      state.unproductiveInput,
    );
    if (useful == null && unproductive == null) {
      state = state.copyWith(
        error: 'Enter at least one tracked hour before saving.',
      );
      return false;
    }
    if ((useful ?? 0) + (unproductive ?? 0) <= 0) {
      state = state.copyWith(
        error: 'A saved day needs at least one hour greater than zero.',
      );
      return false;
    }

    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref
          .read(productivityRepositoryProvider)
          .saveDay(
            day: state.date,
            usefulHours: useful ?? 0,
            unproductiveHours: unproductive ?? 0,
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
    state = state.copyWith(
      usefulInput: '',
      unproductiveInput: '',
      note: '',
      clearFieldErrors: true,
      clearError: true,
    );
  }

  static String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

final productivityControllerProvider =
    NotifierProvider<ProductivityController, ProductivityFormState>(
      ProductivityController.new,
    );
