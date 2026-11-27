import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_app.dart';

Finder navItem(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

void main() {
  testWidgets('creates a task, completes it and opens the detail route',
      (tester) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    await tapAndSettle(tester, navItem('Tasks'));
    expect(find.text('No tasks yet'), findsOneWidget);

    // Open the creation form.
    await tapAndSettle(tester, find.text('New task'));
    expect(find.text('What needs doing?'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Finish the Android report',
    );
    await tester.pump();
    await tapAndSettle(tester, find.text('Create task'));

    // The list updates reactively from the database stream.
    expect(find.text('Finish the Android report'), findsOneWidget);

    // Complete it from the checkbox.
    await tapAndSettle(tester, find.byType(Checkbox).first);
    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox).first);
    expect(checkbox.value, isTrue);

    // Detail route receives the task id as a path argument.
    await tapAndSettle(tester, find.text('Finish the Android report'));
    expect(find.byTooltip('Edit task'), findsOneWidget);
    expect(find.textContaining('Finish the Android report'), findsOneWidget);

    // Edit route opens with the stored values.
    await tapAndSettle(tester, find.byTooltip('Edit task'));
    expect(find.text('Edit task'), findsOneWidget);
    expect(find.text('Finish the Android report'), findsOneWidget);

    await unmountApp(tester);
  });
}
