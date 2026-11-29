import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('login rejects an unknown local profile, then sign up works', (
    tester,
  ) async {
    final harness = await TestHarness.create();
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    // Onboarding is already done and nobody is signed in -> login screen.
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.textContaining('local profile'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Nobody');
    await tapAndSettle(tester, find.text('Continue'));
    expect(find.textContaining('No local profile yet'), findsOneWidget);

    await tapAndSettle(tester, find.text('No profile yet? Create one'));
    expect(find.text('Create your profile'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Anna');
    await tapAndSettle(tester, find.text('Start growing'));

    // Session persisted, router redirected to the dashboard.
    expect(find.text("Today's productivity"), findsOneWidget);
    expect(harness.preferences.getString('signed_in_user'), 'Anna');

    await unmountApp(tester);
  });
}
