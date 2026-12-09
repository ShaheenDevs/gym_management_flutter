import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/ui/views/startup/startup_view.dart';

void main() {
  testWidgets('startup screen explains offline application foundation',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: StartupView(),
      ),
    );

    expect(find.text('Gym Management System'), findsOneWidget);
    expect(find.text('Your gym, managed offline.'), findsOneWidget);
    expect(find.text('Local database: SQLite / Drift'), findsOneWidget);
  });
}
