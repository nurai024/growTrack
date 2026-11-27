import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/app.dart';
import 'package:growtrack/core/constants/app_constants.dart';
import 'package:growtrack/data/api/models/quote_response.dart';
import 'package:growtrack/data/api/quote_api.dart';
import 'package:growtrack/data/database/app_database.dart';
import 'package:growtrack/data/providers/di_providers.dart';
import 'package:growtrack/data/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fake REST client so tests never touch the network.
class FakeQuoteApi implements QuoteApi {
  @override
  Future<QuoteResponse> getRandomQuote() async => const QuoteResponse(
        id: 1,
        quote: 'Small steps compound into real growth.',
        author: 'GrowTrack',
      );
}

class TestHarness {
  TestHarness({required this.database, required this.preferences});

  final AppDatabase database;
  final SharedPreferences preferences;

  Widget get app => ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          databaseProvider.overrideWithValue(database),
          quoteApiProvider.overrideWithValue(FakeQuoteApi()),
          notificationServiceProvider
              .overrideWithValue(NotificationService.instance),
        ],
        child: const GrowTrackApp(),
      );

  static Future<TestHarness> create({
    bool onboardingDone = true,
    String? signedInUser,
    Map<String, Object> extraPrefs = const {},
  }) async {
    final initialValues = <String, Object>{
      AppConstants.prefOnboardingDone: onboardingDone,
      ...extraPrefs,
    };
    if (signedInUser != null) {
      initialValues[AppConstants.prefSignedInUser] = signedInUser;
    }
    SharedPreferences.setMockInitialValues(initialValues);
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase.forTesting(
      DatabaseConnection(NativeDatabase.memory()),
    );
    return TestHarness(database: database, preferences: preferences);
  }
}

/// Pumps repeatedly while allowing real async work (Drift queries) to complete.
/// Deliberately avoids `pumpAndSettle` because loading spinners never settle.
Future<void> pumpUntilSettled(WidgetTester tester, {int rounds = 10}) async {
  for (var index = 0; index < rounds; index++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Tall surface so full forms fit on screen without scrolling in tests.
Future<void> useTallSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(430, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await pumpUntilSettled(tester, rounds: 6);
}

/// Unmounts the app while the test binding can still pump. Disposing the
/// ProviderScope cancels Drift stream queries, which schedule zero-duration
/// timers that must be flushed before the test ends.
Future<void> unmountApp(WidgetTester tester) async {
  // Let snackbars expire so their dismiss timers do not leak into teardown.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump();
}
