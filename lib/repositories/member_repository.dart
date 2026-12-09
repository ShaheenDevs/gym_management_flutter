import '../database/app_database.dart';
import '../database/daos/member_dao.dart';

abstract interface class MemberRepository {
  Future<List<Member>> getAllMembers();
  Stream<List<Member>> watchAllMembers();
  Future<Member?> getMemberById(int id);
  Future<Member?> getMemberByCode(String code);
  Future<List<Member>> searchMembers(String query);
  Future<int> addMember(MembersCompanion member);
  Future<bool> updateMember(Member member);
  Future<int> archiveMember(int id);
}

class LocalMemberRepository implements MemberRepository {
  LocalMemberRepository(AppDatabase database) : _dao = database.memberDao;

  final MemberDao _dao;

  @override
  Future<List<Member>> getAllMembers() => _dao.getAllMembers();

  @override
  Stream<List<Member>> watchAllMembers() => _dao.watchAllMembers();

  @override
  Future<Member?> getMemberById(int id) => _dao.getMemberById(id);

  @override
  Future<Member?> getMemberByCode(String code) => _dao.getMemberByCode(code);

  @override
  Future<List<Member>> searchMembers(String query) =>
      _dao.searchMembers(query);

  @override
  Future<int> addMember(MembersCompanion member) =>
      _dao.insertMember(member);

  @override
  Future<bool> updateMember(Member member) => _dao.updateMember(member);

  @override
  Future<int> archiveMember(int id) => _dao.archiveMember(id);
}
