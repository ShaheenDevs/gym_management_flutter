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
      member(
        code: 'GYM-002',
        name: 'Usman Ali',
        phone: '03111234567',
      ),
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
  });

  test('watches member list updates', () async {
    final expectation = expectLater(
      dao.watchAllMembers(),
      emitsInOrder([isEmpty, hasLength(1)]),
    );

    await dao.insertMember(member());
    await expectation;
  });
}
