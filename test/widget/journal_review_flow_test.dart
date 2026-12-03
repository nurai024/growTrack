import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('journal captures gratitude, learning, energy and opens review', (
    tester,
  ) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Journal'),
      ),
    );

    await tapAndSettle(tester, find.text('Write today'));
    expect(tester.takeException(), isNull, reason: 'journal editor layout');

    // The enhanced daily reflection fields are present.
    expect(find.text('Gratitude'), findsOneWidget);
    expect(find.text('Daily learning'), findsOneWidget);
    expect(find.text('Guided reflection'), findsOneWidget);
    expect(find.text('Energy level'), findsOneWidget);
    expect(find.text('Prompt for this day'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'Shipped the Stage 4 journal',
    );
    await tester.ensureVisible(find.text('Save entry'));
    await tapAndSettle(tester, find.text('Save entry'));
    expect(tester.takeException(), isNull, reason: 'journal list after save');

    // Back on the journal list with the saved entry and weekly summary. The
    // text appears in both today's card and the entry list.
    expect(find.text('Shipped the Stage 4 journal'), findsWidgets);
    expect(
      find.text('You journaled 1 of 7 days this week'),
      findsOneWidget,
    );

    // The weekly review opens from the journal card and uses real data.
    await tapAndSettle(tester, find.text('Review'));
    expect(tester.takeException(), isNull, reason: 'weekly review layout');
    expect(find.text('Weekly review'), findsOneWidget);
    expect(find.text('How these numbers work'), findsOneWidget);
    expect(find.textContaining('Journal'), findsWidgets);

    await unmountApp(tester);
  });
}
