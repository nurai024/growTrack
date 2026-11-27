import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

Finder navItem(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

void main() {
  testWidgets('bottom navigation switches between the five main tabs',
      (tester) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    // Dashboard is the initial route.
    expect(find.text("Today's productivity"), findsOneWidget);

    await tapAndSettle(tester, navItem('Tasks'));
    expect(find.textContaining('tasks still open'), findsOneWidget);
    expect(find.text('New task'), findsOneWidget);

    await tapAndSettle(tester, navItem('Analytics'));
    // No data yet in this fresh database: the empty state must be shown.
    expect(find.textContaining('No data for'), findsOneWidget);

    await tapAndSettle(tester, navItem('Journal'));
    expect(find.text('Memorable Moment of the Day'), findsOneWidget);

    await tapAndSettle(tester, navItem('Settings'));
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);

    // Returning to the dashboard keeps the shell state alive.
    await tapAndSettle(tester, navItem('Home'));
    expect(find.text("Today's productivity"), findsOneWidget);

    await unmountApp(tester);
  });
}
