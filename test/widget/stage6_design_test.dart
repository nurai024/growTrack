import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/core/utils/app_date.dart';
import 'package:growtrack/data/repositories/journal_repository.dart';
import 'package:growtrack/data/repositories/task_repository.dart';

import '../support/test_app.dart';

Finder navItem(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('Today shows greeting, priorities and real productivity data', (
    tester,
  ) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.runAsync(() async {
      final tasks = TaskRepository(harness.database.taskDao);
      final priority = await tasks.createTask(
        title: 'Submit the Android report',
        category: TaskCategory.study,
        priority: TaskPriority.high,
        dueDate: AppDate.today(),
      );
      await tasks.createTask(
        title: 'Read one chapter',
        category: TaskCategory.reading,
        priority: TaskPriority.medium,
        dueDate: AppDate.addDays(AppDate.today(), 1),
      );
      await JournalRepository(harness.database.journalDao).saveEntry(
        JournalDraft(date: AppDate.today(), bestMoment: 'A calm morning walk'),
      );
      // A completed priority also feeds the growth timeline.
      await tasks.toggleCompleted(priority, true);
      await tasks.createTask(
        title: 'Plan tomorrow',
        category: TaskCategory.personal,
        priority: TaskPriority.low,
      );
    });

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    expect(find.textContaining('Good '), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text("Today's three priorities"), findsOneWidget);
    expect(find.text('Read one chapter'), findsOneWidget);
    expect(find.text("Today's productivity"), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);

    // Five destinations are present with clear labels for accessibility.
    for (final label in ['Today', 'Planner', 'Focus', 'Growth', 'Profile']) {
      expect(navItem(label), findsOneWidget);
    }

    await tapAndSettle(tester, navItem('Growth'));
    expect(find.text('Your story so far'), findsOneWidget);
    expect(find.text('A calm morning walk'), findsOneWidget);
    expect(find.text('Submit the Android report'), findsOneWidget);

    await unmountApp(tester);
  });

  testWidgets('Profile switches between light and dark themes', (tester) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await useTallSurface(tester);

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    await tapAndSettle(tester, navItem('Profile'));
    expect(find.text('Appearance'), findsOneWidget);

    await tapAndSettle(tester, find.text('Dark'));
    expect(
      Theme.of(tester.element(find.text('Appearance').first)).brightness,
      Brightness.dark,
    );

    await tapAndSettle(tester, find.text('Light'));
    expect(
      Theme.of(tester.element(find.text('Appearance').first)).brightness,
      Brightness.light,
    );

    await unmountApp(tester);
  });

  testWidgets('wide screens show all five destinations in a rail', (
    tester,
  ) async {
    final harness = await TestHarness.create(signedInUser: 'Anna');
    addTearDown(harness.database.close);
    await tester.binding.setSurfaceSize(const Size(1080, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(harness.app);
    await pumpUntilSettled(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    final rail = find.byType(NavigationRail);
    for (final label in ['Today', 'Planner', 'Focus', 'Growth', 'Profile']) {
      expect(
        find.descendant(of: rail, matching: find.text(label)),
        findsWidgets,
      );
    }

    await unmountApp(tester);
  });
}
