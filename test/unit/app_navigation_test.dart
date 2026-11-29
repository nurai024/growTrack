import 'package:flutter_test/flutter_test.dart';
import 'package:growtrack/core/navigation/app_navigation.dart';

void main() {
  setUp(AppNavigation.reset);

  test('accepts the first navigation to a location', () {
    expect(AppNavigation.accept('/tasks/1'), isTrue);
  });

  test('drops an immediate repeat of the same location', () {
    expect(AppNavigation.accept('/tasks/1'), isTrue);
    expect(AppNavigation.accept('/tasks/1'), isFalse);
    expect(AppNavigation.accept('/tasks/1'), isFalse);
  });

  test('still allows a different location immediately', () {
    expect(AppNavigation.accept('/tasks/1'), isTrue);
    expect(AppNavigation.accept('/tasks/2'), isTrue);
  });

  test('allows the same location again after the debounce window', () async {
    expect(AppNavigation.accept('/planner'), isTrue);
    await Future<void>.delayed(
      AppNavigation.duplicateWindow + const Duration(milliseconds: 20),
    );
    expect(AppNavigation.accept('/planner'), isTrue);
  });
}
