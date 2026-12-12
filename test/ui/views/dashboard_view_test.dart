import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/ui/views/dashboard/dashboard_view.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    await locator.reset();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    locator.registerSingleton<AppDatabase>(database);
    locator.registerSingleton<AuthSessionService>(
      AuthSessionService()..start(
        const AuthenticatedUser(
          id: 1,
          username: 'admin',
          displayName: 'Admin',
          role: UserRole.admin,
        ),
      ),
    );
  });

  tearDown(() async {
    await database.close();
    await locator.reset();
  });

  testWidgets('active subscription metric opens its member details', (
    tester,
  ) async {
    final today = DateTime.now();
    final startDate = DateTime(today.year, today.month, today.day);
    final memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-ACTIVE-001',
            fullName: 'Active Test Member',
            phone: '03001234567',
            registrationDate: startDate,
          ),
        );
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly Plan',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );
    await database
        .into(database.subscriptions)
        .insert(
          SubscriptionsCompanion.insert(
            memberId: memberId,
            planId: planId,
            startDate: startDate,
            endDate: startDate.add(const Duration(days: 30)),
            priceMinorUnits: 500000,
          ),
        );

    await tester.pumpWidget(const MaterialApp(home: DashboardView()));
    await tester.pumpAndSettle();

    final metric = find.text('Active subscriptions');
    await tester.ensureVisible(metric);
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    final metricCard = find.ancestor(
      of: metric,
      matching: find.byType(InkWell),
    );
    await tester.tap(metricCard);
    await tester.pumpAndSettle();

    expect(find.text('Active Test Member'), findsOneWidget);
    expect(find.textContaining('GYM-ACTIVE-001'), findsOneWidget);
    expect(find.textContaining('Monthly Plan'), findsOneWidget);
  });

  testWidgets('dashboard metric cards open their detail sheets', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-TODAY-001',
            fullName: 'Today Dashboard Member',
            phone: '03001234567',
            registrationDate: today,
          ),
        );
    await database
        .into(database.attendanceRecords)
        .insert(
          AttendanceRecordsCompanion.insert(
            memberId: memberId,
            checkInAt: Value(today.add(const Duration(hours: 9))),
          ),
        );
    await database
        .into(database.payments)
        .insert(
          PaymentsCompanion.insert(
            memberId: memberId,
            amountMinorUnits: 125000,
            paidAt: Value(today.add(const Duration(hours: 10))),
          ),
        );

    await tester.pumpWidget(const MaterialApp(home: DashboardView()));
    await tester.pumpAndSettle();

    Future<void> openCard(String title) async {
      final label = find.text(title);
      await tester.ensureVisible(label);
      final screenHeight = tester.getSize(find.byType(Scaffold).first).height;
      final labelRect = tester.getRect(label);
      if (labelRect.top < 100) {
        await tester.drag(find.byType(ListView).first, const Offset(0, 120));
        await tester.pumpAndSettle();
      } else if (labelRect.bottom > screenHeight - 100) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -240));
        await tester.pumpAndSettle();
      }
      final card = find.ancestor(of: label, matching: find.byType(InkWell));
      await tester.tap(card.first);
      await tester.pumpAndSettle();
    }

    Future<void> closeSheet() async {
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }

    await openCard('Total members');
    expect(find.text('Today Dashboard Member'), findsOneWidget);
    await closeSheet();

    await openCard('Active members');
    expect(find.text('Today Dashboard Member'), findsOneWidget);
    await closeSheet();

    await openCard('Active subscriptions');
    expect(
      find.text('There are no active subscriptions today.'),
      findsOneWidget,
    );
    await closeSheet();

    await openCard("Today's check-ins");
    expect(find.text('Today Dashboard Member'), findsOneWidget);
    await closeSheet();

    await openCard("Today's collections");
    expect(find.text('Today Dashboard Member'), findsOneWidget);
    expect(find.text('PKR 1250.00'), findsNWidgets(2));
  });
}
