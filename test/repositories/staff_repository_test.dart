import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/staff_repository.dart';

void main() {
  late AppDatabase database;
  late StaffRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = StaffRepository(database);
  });

  tearDown(() async => database.close());

  Future<int> addStaff({String type = 'trainer'}) => repository.addStaff(
    StaffProfilesCompanion.insert(
      fullName: 'Test Person',
      staffType: type,
      designation: type == 'trainer' ? 'Fitness Coach' : 'Receptionist',
      phone: '03001234567',
      monthlySalaryMinorUnits: const drift.Value(4500000),
      joiningDate: DateTime(2026, 1, 1),
    ),
  );

  test('creates and filters trainer and staff profiles', () async {
    await addStaff();
    await addStaff(type: 'staff');

    expect(await repository.getStaff(), hasLength(2));
    expect(await repository.getStaff(staffType: 'trainer'), hasLength(1));

    final trainer = (await repository.getStaff(staffType: 'trainer')).single;
    await repository.setStaffStatus(trainer.id, 'inactive');
    expect(await repository.getStaff(status: 'active'), hasLength(1));
    expect(await repository.getStaff(status: 'inactive'), hasLength(1));
  });

  test('rejects invalid staff types and status values', () async {
    expect(
      () => repository.addStaff(
        StaffProfilesCompanion.insert(
          fullName: 'Invalid Type',
          staffType: 'manager',
          designation: 'Manager',
          phone: '03001234567',
          joiningDate: DateTime(2026, 1, 1),
        ),
      ),
      throwsA(isA<StateError>()),
    );

    final staffId = await addStaff();
    expect(
      () => repository.setStaffStatus(staffId, 'deleted'),
      throwsA(isA<StateError>()),
    );
  });

  test('schedules shifts for active staff and rejects invalid times', () async {
    final staffId = await addStaff();
    await repository.addSchedule(
      StaffSchedulesCompanion.insert(
        staffId: staffId,
        title: 'Morning training',
        startAt: DateTime(2026, 4, 1, 8),
        endAt: DateTime(2026, 4, 1, 12),
      ),
    );

    final shifts = await repository.getSchedules(staffId: staffId);
    expect(shifts, hasLength(1));
    expect(shifts.single.title, 'Morning training');

    await expectLater(
      repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Invalid shift',
          startAt: DateTime(2026, 4, 1, 12),
          endAt: DateTime(2026, 4, 1, 11),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects overlapping shifts for the same staff member', () async {
    final staffId = await addStaff();
    await repository.addSchedule(
      StaffSchedulesCompanion.insert(
        staffId: staffId,
        title: 'First shift',
        startAt: DateTime(2026, 4, 1, 8),
        endAt: DateTime(2026, 4, 1, 12),
      ),
    );

    await expectLater(
      repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Overlapping shift',
          startAt: DateTime(2026, 4, 1, 11),
          endAt: DateTime(2026, 4, 1, 14),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'schedule date filtering includes shifts overlapping the range',
    () async {
      final staffId = await addStaff();
      await repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Early shift crossing into range',
          startAt: DateTime(2026, 4, 1, 7),
          endAt: DateTime(2026, 4, 1, 11),
        ),
      );
      await repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Outside range',
          startAt: DateTime(2026, 4, 1, 12),
          endAt: DateTime(2026, 4, 1, 13),
        ),
      );

      final filtered = await repository.getSchedules(
        from: DateTime(2026, 4, 1, 9),
        to: DateTime(2026, 4, 1, 10),
      );
      expect(filtered, hasLength(1));
      expect(filtered.single.title, 'Early shift crossing into range');
    },
  );

  test(
    'salary period filtering includes payments overlapping the range',
    () async {
      final staffId = await addStaff();
      await repository.addSalaryPayment(
        StaffSalaryPaymentsCompanion.insert(
          staffId: staffId,
          periodStart: DateTime(2026, 3, 1),
          periodEnd: DateTime(2026, 3, 31),
          amountMinorUnits: 4500000,
        ),
      );
      await repository.addSalaryPayment(
        StaffSalaryPaymentsCompanion.insert(
          staffId: staffId,
          periodStart: DateTime(2026, 4, 1),
          periodEnd: DateTime(2026, 4, 30),
          amountMinorUnits: 4500000,
        ),
      );

      final filtered = await repository.getSalaryPayments(
        from: DateTime(2026, 3, 15),
        to: DateTime(2026, 3, 20),
      );
      expect(filtered, hasLength(1));
      expect(filtered.single.periodStart, DateTime(2026, 3, 1));
    },
  );

  test(
    'schedule update rejects conflicts with another scheduled shift',
    () async {
      final staffId = await addStaff();
      await repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'First shift',
          startAt: DateTime(2026, 4, 1, 8),
          endAt: DateTime(2026, 4, 1, 12),
        ),
      );
      await repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Second shift',
          startAt: DateTime(2026, 4, 1, 13),
          endAt: DateTime(2026, 4, 1, 16),
        ),
      );
      final shifts = await repository.getSchedules(staffId: staffId);

      await expectLater(
        repository.updateSchedule(
          shifts.last.copyWith(
            startAt: DateTime(2026, 4, 1, 11),
            endAt: DateTime(2026, 4, 1, 14),
          ),
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('rejects scheduling inactive staff', () async {
    final staffId = await addStaff();
    await repository.setStaffStatus(staffId, 'inactive');

    await expectLater(
      repository.addSchedule(
        StaffSchedulesCompanion.insert(
          staffId: staffId,
          title: 'Evening shift',
          startAt: DateTime(2026, 4, 1, 17),
          endAt: DateTime(2026, 4, 1, 20),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('records salary payments and rejects zero or invalid period', () async {
    final staffId = await addStaff();
    await repository.addSalaryPayment(
      StaffSalaryPaymentsCompanion.insert(
        staffId: staffId,
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        amountMinorUnits: 4500000,
        paymentMethod: const drift.Value('bank'),
      ),
    );

    final payments = await repository.getSalaryPayments(staffId: staffId);
    expect(payments, hasLength(1));
    expect(payments.single.amountMinorUnits, 4500000);
    expect(payments.single.paymentMethod, 'bank');

    await expectLater(
      repository.addSalaryPayment(
        StaffSalaryPaymentsCompanion.insert(
          staffId: staffId,
          periodStart: DateTime(2026, 3, 1),
          periodEnd: DateTime(2026, 3, 31),
          amountMinorUnits: 0,
        ),
      ),
      throwsA(isA<StateError>()),
    );

    await expectLater(
      repository.addSalaryPayment(
        StaffSalaryPaymentsCompanion.insert(
          staffId: staffId,
          periodStart: DateTime(2026, 4, 30),
          periodEnd: DateTime(2026, 4, 1),
          amountMinorUnits: 1000,
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
