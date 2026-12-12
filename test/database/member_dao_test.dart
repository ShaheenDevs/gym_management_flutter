import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/database/daos/member_dao.dart';

void main() {
  late AppDatabase database;
  late MemberDao dao;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dao = database.memberDao;
  });

  tearDown(() async {
    await database.close();
  });

  MembersCompanion member({
    String code = 'GYM-001',
    String name = 'Ayesha Khan',
    String phone = '03001234567',
  }) {
    return MembersCompanion.insert(
      memberCode: code,
      fullName: name,
      phone: phone,
      registrationDate: DateTime(2026, 1, 1),
    );
  }

  test('inserts and retrieves a member by ID and member code', () async {
    final id = await dao.insertMember(member());

    final byId = await dao.getMemberById(id);
    final byCode = await dao.getMemberByCode('GYM-001');

    expect(byId?.fullName, 'Ayesha Khan');
    expect(byCode?.id, id);
  });

  test('searches members by name, phone, and member code', () async {
    await dao.insertMember(member());
    await dao.insertMember(
      member(code: 'GYM-002', name: 'Usman Ali', phone: '03111234567'),
    );

    expect((await dao.searchMembers('Ayesha')).length, 1);
    expect((await dao.searchMembers('03111')).single.fullName, 'Usman Ali');
    expect((await dao.searchMembers('GYM-001')).single.fullName, 'Ayesha Khan');
    expect((await dao.searchMembers('  ')).length, 2);
  });

  test('updates and archives a member without deleting the record', () async {
    final id = await dao.insertMember(member());
    final existing = (await dao.getMemberById(id))!;

    await dao.updateMember(existing.copyWith(fullName: 'Ayesha Ahmed'));
    expect((await dao.getMemberById(id))?.fullName, 'Ayesha Ahmed');

    expect(await dao.archiveMember(id), 1);
    final archived = await dao.getMemberById(id);
    expect(archived?.status, 'archived');

    expect(await dao.activateMember(id), 1);
    final activated = await dao.getMemberById(id);
    expect(activated?.status, 'active');
    expect(await dao.searchMembers('', status: 'archived'), isEmpty);
    expect((await dao.searchMembers('', status: 'active')).single.id, id);
  });

  test('persists optional gender and date of birth profile fields', () async {
    final dateOfBirth = DateTime(2001, 5, 14);
    final id = await dao.insertMember(
      MembersCompanion.insert(
        memberCode: 'GYM-PROFILE-001',
        fullName: 'Sara Ahmed',
        phone: '03001234567',
        gender: const Value('female'),
        dateOfBirth: Value(dateOfBirth),
        registrationDate: DateTime(2026, 1, 1),
      ),
    );

    final stored = await dao.getMemberById(id);
    expect(stored?.gender, 'female');
    expect(stored?.dateOfBirth, dateOfBirth);

    await dao.updateMember(
      stored!.copyWith(
        gender: const Value('other'),
        dateOfBirth: const Value(null),
      ),
    );
    final updated = await dao.getMemberById(id);
    expect(updated?.gender, 'other');
    expect(updated?.dateOfBirth, null);
  });

  test('filters active, archived, and all members', () async {
    final activeId = await dao.insertMember(member());
    final archivedId = await dao.insertMember(
      member(code: 'GYM-002', name: 'Usman Ali'),
    );
    await dao.archiveMember(archivedId);

    expect(
      (await dao.searchMembers('', status: 'active')).map((m) => m.id),
      contains(activeId),
    );
    expect(
      (await dao.searchMembers('', status: 'active')).map((m) => m.id),
      isNot(contains(archivedId)),
    );
    expect(
      (await dao.searchMembers('', status: 'archived')).single.id,
      archivedId,
    );
    expect((await dao.searchMembers('')).length, 2);
  });

  test(
    'returns member subscription, payment, and attendance history',
    () async {
      final memberId = await dao.insertMember(member());
      final planId = await database
          .into(database.membershipPlans)
          .insert(
            MembershipPlansCompanion.insert(
              name: 'Monthly',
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
              startDate: DateTime(2026, 1, 1),
              endDate: DateTime(2026, 1, 31),
              priceMinorUnits: 500000,
            ),
          );
      await database
          .into(database.payments)
          .insert(
            PaymentsCompanion.insert(
              memberId: memberId,
              amountMinorUnits: 500000,
            ),
          );
      await database
          .into(database.attendanceRecords)
          .insert(AttendanceRecordsCompanion.insert(memberId: memberId));

      expect(await dao.getMemberSubscriptions(memberId), hasLength(1));
      expect(await dao.getMemberPayments(memberId), hasLength(1));
      expect(await dao.getMemberAttendance(memberId), hasLength(1));
    },
  );

  test('watches member list updates', () async {
    await dao.insertMember(member());

    await expectLater(dao.watchAllMembers(), emits(hasLength(1)));
  });
}
