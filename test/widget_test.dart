import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/ui/views/startup/startup_view.dart';
import 'package:gym_management_flutter/main.dart';

void main() {
  test('app is available in 2026 and expires after 2026', () {
    expect(
      isAppExpired(currentTime: DateTime(2026, 12, 31, 23, 59, 59)),
      isFalse,
    );
    expect(isAppExpired(currentTime: DateTime(2027, 1, 1)), isTrue);
  });

  testWidgets('startup screen keeps offline foundation content', (
    WidgetTester tester,
  ) async {
    await locator.reset();
    await setupLocator();
    await tester.pumpWidget(const MaterialApp(home: StartupView()));

    expect(find.text('Gym Management System'), findsOneWidget);
    expect(find.text('Your gym, managed offline.'), findsOneWidget);
    expect(find.text('Local database'), findsOneWidget);
    expect(find.text('SQLite / Drift'), findsOneWidget);
    expect(find.text('Core functionality'), findsOneWidget);
    expect(find.text('Offline-first'), findsOneWidget);
  });
}
