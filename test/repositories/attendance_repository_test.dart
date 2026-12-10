import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/attendance_repository.dart';

void main() {
  late AppDatabase database;
  late AttendanceRepository repository;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AttendanceRepository(database);
  });

  tearDown(() async => database.close());

  Future<int> addMember({String status = 'active'}) =>
      database.into(database.members).insert(
        MembersCompanion.insert(
          memberCode: 'GYM-${DateTime.now().microsecondsSinceEpoch}',
          fullName: 'Test Member',
          phone: '03001234567',
          registrationDate: DateTime(2026, 1, 1),
          status: drift.Value(status),
        ),
      );

  test('checks a member in and checks the session out', () async {
    final memberId = await addMember();
    final recordId = await repository.checkIn(memberId: memberId);
    expect(await repository.getOpenAttendance(memberId), isNotNull);

    await repository.checkOut(recordId);
    expect(await repository.getOpenAttendance(memberId), isNull);
    final history = await repository.getHistory(memberId: memberId);
    expect(history, hasLength(1));
    expect(history.single.checkOutAt, isNotNull);
  });

  test('rejects duplicate open check-in', () async {
    final memberId = await addMember();
    await repository.checkIn(memberId: memberId);
    await expectLater(
      repository.checkIn(memberId: memberId),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects archived members', () async {
    final memberId = await addMember(status: 'archived');
    await expectLater(
      repository.checkIn(memberId: memberId),
      throwsA(isA<StateError>()),
    );
  });

  test('filters attendance history by member', () async {
    final first = await addMember();
    final second = await addMember();
    await repository.checkIn(memberId: first);
    await repository.checkIn(memberId: second);
    expect(await repository.getHistory(memberId: first), hasLength(1));
  });
}
