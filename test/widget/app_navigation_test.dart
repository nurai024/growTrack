import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

Finder navItem(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('bottom navigation switches between the five main tabs', (
    tester,
  ) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    // Today is the initial route.
    expect(find.text("Today's productivity"), findsOneWidget);
    for (final label in ['Today', 'Planner', 'Focus', 'Growth', 'Profile']) {
      expect(navItem(label), findsOneWidget);
    }

    await tapAndSettle(tester, navItem('Planner'));
    expect(find.text('A realistic plan beats a long list'), findsOneWidget);

    await tapAndSettle(tester, navItem('Focus'));
    expect(find.text('Ready for deep work?'), findsOneWidget);

    await tapAndSettle(tester, navItem('Growth'));
    // No records yet: the timeline shows its real empty state.
    expect(find.text('Your timeline starts today'), findsOneWidget);

    await tapAndSettle(tester, navItem('Profile'));
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);

    // Returning to Today keeps the shell state alive.
    await tapAndSettle(tester, navItem('Today'));
    expect(find.text("Today's productivity"), findsOneWidget);

    await unmountApp(tester);
  });
}
