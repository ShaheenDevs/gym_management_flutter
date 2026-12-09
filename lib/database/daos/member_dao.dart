import 'package:drift/drift.dart';

import '../app_database.dart';

part 'member_dao.g.dart';

@DriftAccessor(tables: [Members])
class MemberDao extends DatabaseAccessor<AppDatabase>
    with _$MemberDaoMixin {
  MemberDao(super.db);

  Future<List<Member>> getAllMembers() {
    return (select(members)..orderBy([(table) => OrderingTerm.asc(table.fullName)]))
        .get();
  }

  Stream<List<Member>> watchAllMembers() {
    return (select(members)..orderBy([(table) => OrderingTerm.asc(table.fullName)]))
        .watch();
  }

  Future<Member?> getMemberById(int id) {
    return (select(members)..where((table) => table.id.equals(id)))
        .getSingleOrNull();
  }

  Future<Member?> getMemberByCode(String code) {
    return (select(members)..where((table) => table.memberCode.equals(code)))
        .getSingleOrNull();
  }

  Future<List<Member>> searchMembers(String query) {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return getAllMembers();

    return (select(members)
          ..where(
            (table) =>
                table.fullName.contains(normalizedQuery) |
                table.phone.contains(normalizedQuery) |
                table.memberCode.contains(normalizedQuery),
          )
          ..orderBy([(table) => OrderingTerm.asc(table.fullName)]))
        .get();
  }

  Future<int> insertMember(MembersCompanion member) {
    return into(members).insert(member);
  }

  Future<bool> updateMember(Member member) {
    return update(members).replace(member);
  }

  Future<int> archiveMember(int id) {
    return (update(members)..where((table) => table.id.equals(id))).write(
      MembersCompanion(
        status: const Value('archived'),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
