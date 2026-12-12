import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('landscape width shows a navigation rail instead of a bar', (
    tester,
  ) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await tester.binding.setSurfaceSize(const Size(1080, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    // The short landscape viewport gets a side rail so lists stay scrollable.
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text("Today's productivity"), findsOneWidget);

    // Tabs still switch through the rail.
    await tapAndSettle(tester, find.byIcon(Icons.view_timeline_outlined));
    expect(find.text('A realistic plan beats a long list'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('narrow width keeps the bottom navigation bar', (tester) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await unmountApp(tester);
  });
}
