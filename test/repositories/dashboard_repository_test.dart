import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/dashboard_repository.dart';

void main() {
  late AppDatabase database;
  late DashboardRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = DashboardRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('returns zero values for a new gym database', () async {
    final summary = await repository.loadSummary();

    expect(summary.totalMembers, 0);
    expect(summary.activeMembers, 0);
    expect(summary.activeSubscriptions, 0);
    expect(summary.todayAttendance, 0);
    expect(summary.todayCollectionsMinorUnits, 0);
  });

  test('counts members from the local database', () async {
    await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-001',
            fullName: 'Ayesha Khan',
            phone: '03001234567',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );

    final summary = await repository.loadSummary();

    expect(summary.totalMembers, 1);
    expect(summary.activeMembers, 1);
  });

  test('counts and lists subscriptions active today', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 500000,
          ),
        );

    Future<int> addSubscription({
      required String memberCode,
      required DateTime startDate,
      required DateTime endDate,
      String status = 'active',
    }) async {
      final memberId = await database
          .into(database.members)
          .insert(
            MembersCompanion.insert(
              memberCode: memberCode,
              fullName: memberCode,
              phone: '03001234567',
              registrationDate: today,
            ),
          );
      return database
          .into(database.subscriptions)
          .insert(
            SubscriptionsCompanion.insert(
              memberId: memberId,
              planId: planId,
              startDate: startDate,
              endDate: endDate,
              priceMinorUnits: 500000,
              status: Value(status),
            ),
          );
    }

    await addSubscription(
      memberCode: 'GYM-CURRENT',
      startDate: today,
      endDate: today,
    );
    await addSubscription(
      memberCode: 'GYM-EXPIRED',
      startDate: today.subtract(const Duration(days: 31)),
      endDate: today.subtract(const Duration(days: 1)),
    );
    await addSubscription(
      memberCode: 'GYM-UPCOMING',
      startDate: today.add(const Duration(days: 1)),
      endDate: today.add(const Duration(days: 31)),
    );
    await addSubscription(
      memberCode: 'GYM-PAUSED',
      startDate: today,
      endDate: today.add(const Duration(days: 30)),
      status: 'paused',
    );

    final summary = await repository.loadSummary();
    final activeSubscriptions = await repository.getActiveSubscriptions();

    expect(summary.activeSubscriptions, 1);
    expect(activeSubscriptions, hasLength(1));
    expect(activeSubscriptions.single.member.memberCode, 'GYM-CURRENT');
    expect(activeSubscriptions.single.plan.name, 'Monthly');
  });

  test(
    'counts and lists attendance and completed payments for today',
    () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final memberId = await database
          .into(database.members)
          .insert(
            MembersCompanion.insert(
              memberCode: 'GYM-TODAY',
              fullName: 'Today Member',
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
          .into(database.attendanceRecords)
          .insert(
            AttendanceRecordsCompanion.insert(
              memberId: memberId,
              checkInAt: Value(today.subtract(const Duration(minutes: 1))),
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
      await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              memberId: memberId,
              amountMinorUnits: 80000,
              paidAt: Value(today.subtract(const Duration(minutes: 1))),
            ),
          );
      await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              memberId: memberId,
              amountMinorUnits: 25000,
              status: const Value('pending'),
              paidAt: Value(today.add(const Duration(hours: 11))),
            ),
          );

      final summary = await repository.loadSummary();
      final attendance = await repository.getTodayAttendance();
      final collections = await repository.getTodayCollections();

      expect(summary.todayAttendance, 1);
      expect(summary.todayCollectionsMinorUnits, 125000);
      expect(attendance, hasLength(1));
      expect(attendance.single.member.fullName, 'Today Member');
      expect(collections, hasLength(1));
      expect(collections.single.member.fullName, 'Today Member');
      expect(collections.single.payment.amountMinorUnits, 125000);
    },
  );
}
