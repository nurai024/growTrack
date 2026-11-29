import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/constants/enums.dart';
import 'package:growtrack/features/tasks/application/task_form_controller.dart';

void main() {
  test('reopening a new task form clears the previous draft', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(taskFormControllerProvider.notifier);

    controller.initialiseFor(null, taskId: null);
    controller.setTitle('First draft');
    controller.setRecurrenceKind(RecurrenceKind.weekly);
    controller.setRecurrenceEndDate(DateTime(2026, 12, 26));

    // Leaving the form and creating another task must not inherit anything.
    controller.initialiseFor(null, taskId: null);

    final state = container.read(taskFormControllerProvider);
    expect(state.title, isEmpty);
    expect(state.recurrenceKind, RecurrenceKind.none);
    expect(state.recurrenceEndDate, isNull);
    expect(state.dueDate, isNull);
  });
}
