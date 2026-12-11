import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/ui/views/startup/startup_view.dart';

void main() {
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
