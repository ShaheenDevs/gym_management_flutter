import '../database/app_database.dart';
import '../database/daos/member_dao.dart';

class MemberHistory {
  const MemberHistory({
    required this.subscriptions,
    required this.payments,
    required this.attendance,
  });

  final List<Subscription> subscriptions;
  final List<Payment> payments;
  final List<AttendanceRecord> attendance;
}

abstract interface class MemberRepository {
  Future<List<Member>> getAllMembers();
  Stream<List<Member>> watchAllMembers();
  Future<Member?> getMemberById(int id);
  Future<Member?> getMemberByCode(String code);
  Future<List<Member>> searchMembers(String query, {String? status});
  Future<MemberHistory> getMemberHistory(int memberId);
  Future<int> addMember(MembersCompanion member);
  Future<bool> updateMember(Member member);
  Future<int> archiveMember(int id);
  Future<int> activateMember(int id);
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
  Future<List<Member>> searchMembers(String query, {String? status}) =>
      _dao.searchMembers(query, status: status);

  @override
  Future<MemberHistory> getMemberHistory(int id) async {
    final subscriptions = await _dao.getMemberSubscriptions(id);
    final payments = await _dao.getMemberPayments(id);
    final attendance = await _dao.getMemberAttendance(id);
    return MemberHistory(
      subscriptions: subscriptions,
      payments: payments,
      attendance: attendance,
    );
  }

  @override
  Future<int> addMember(MembersCompanion member) => _dao.insertMember(member);
  @override
  Future<bool> updateMember(Member member) => _dao.updateMember(member);
  @override
  Future<int> archiveMember(int id) => _dao.archiveMember(id);
  @override
  Future<int> activateMember(int id) => _dao.activateMember(id);
}
