import 'package:drift/drift.dart';

import '../app_database.dart';

part 'subscription_dao.g.dart';

@DriftAccessor(tables: [Subscriptions, Members, MembershipPlans])
class SubscriptionDao extends DatabaseAccessor<AppDatabase>
    with _$SubscriptionDaoMixin {
  SubscriptionDao(super.db);

  Future<List<Subscription>> getAllSubscriptions() => (select(
    subscriptions,
  )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).get();

  Stream<List<Subscription>> watchAllSubscriptions() => (select(
    subscriptions,
  )..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();

  Future<List<Subscription>> getMemberSubscriptions(int memberId) =>
      (select(subscriptions)
            ..where((t) => t.memberId.equals(memberId))
            ..orderBy([(t) => OrderingTerm.desc(t.startDate)]))
          .get();

  Future<Subscription?> getSubscriptionById(int id) =>
      (select(subscriptions)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Subscription?> getRenewalFor(int subscriptionId) =>
      (select(subscriptions)
            ..where((t) => t.renewedFromSubscriptionId.equals(subscriptionId)))
          .getSingleOrNull();

  Future<int> insertSubscription(SubscriptionsCompanion value) =>
      into(subscriptions).insert(value);

  Future<bool> updateSubscription(Subscription value) =>
      update(subscriptions).replace(value.copyWith(updatedAt: DateTime.now()));

  Future<int> setStatus(int id, String status) =>
      (update(subscriptions)..where((t) => t.id.equals(id))).write(
        SubscriptionsCompanion(
          status: Value(status),
          updatedAt: Value(DateTime.now()),
        ),
      );
}
