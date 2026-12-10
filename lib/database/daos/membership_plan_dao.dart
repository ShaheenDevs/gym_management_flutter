import 'package:drift/drift.dart';

import '../app_database.dart';

part 'membership_plan_dao.g.dart';

@DriftAccessor(tables: [MembershipPlans])
class MembershipPlanDao extends DatabaseAccessor<AppDatabase>
    with _$MembershipPlanDaoMixin {
  MembershipPlanDao(super.db);

  Future<List<MembershipPlan>> getAllPlans() {
    return (select(membershipPlans)
          ..orderBy([(table) => OrderingTerm.asc(table.name)]))
        .get();
  }

  Future<List<MembershipPlan>> getActivePlans() {
    return (select(membershipPlans)
          ..where((table) => table.isActive.equals(true))
          ..orderBy([(table) => OrderingTerm.asc(table.name)]))
        .get();
  }

  Stream<List<MembershipPlan>> watchAllPlans() {
    return (select(membershipPlans)
          ..orderBy([(table) => OrderingTerm.asc(table.name)]))
        .watch();
  }

  Future<MembershipPlan?> getPlanById(int id) {
    return (select(membershipPlans)..where((table) => table.id.equals(id)))
        .getSingleOrNull();
  }

  Future<int> insertPlan(MembershipPlansCompanion plan) {
    return into(membershipPlans).insert(plan);
  }

  Future<bool> updatePlan(MembershipPlan plan) {
    return update(membershipPlans).replace(
      plan.copyWith(updatedAt: DateTime.now()),
    );
  }

  Future<int> setPlanActive(int id, bool isActive) {
    return (update(membershipPlans)..where((table) => table.id.equals(id)))
        .write(
      MembershipPlansCompanion(
        isActive: Value(isActive),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
