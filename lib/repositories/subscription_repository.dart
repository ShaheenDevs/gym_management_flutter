import 'package:drift/drift.dart';

import '../database/app_database.dart';

class LocalSubscriptionRepository {
  LocalSubscriptionRepository(this._database);

  final AppDatabase _database;

  Future<List<Subscription>> getAll() =>
      _database.subscriptionDao.getAllSubscriptions();

  Stream<List<Subscription>> watchAll() =>
      _database.subscriptionDao.watchAllSubscriptions();

  Future<int> create({
    required int memberId,
    required int planId,
    required DateTime startDate,
    int discountMinorUnits = 0,
    int? renewedFromSubscriptionId,
  }) async {
    return _database.transaction(() async {
      final member = await (_database.select(
        _database.members,
      )..where((t) => t.id.equals(memberId))).getSingleOrNull();
      if (member == null || member.status != 'active') {
        throw StateError('Select an active member.');
      }
      final plan = await _database.membershipPlanDao.getPlanById(planId);
      if (plan == null || !plan.isActive) {
        throw StateError('Select an active membership plan.');
      }
      if (discountMinorUnits < 0 || discountMinorUnits > plan.priceMinorUnits) {
        throw ArgumentError.value(discountMinorUnits, 'discountMinorUnits');
      }
      final normalizedStart = DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
      );
      final endDate = normalizedStart.add(Duration(days: plan.durationDays));
      final id = await _database.subscriptionDao.insertSubscription(
        SubscriptionsCompanion.insert(
          memberId: memberId,
          planId: planId,
          renewedFromSubscriptionId: Value(renewedFromSubscriptionId),
          startDate: normalizedStart,
          endDate: endDate,
          priceMinorUnits: plan.priceMinorUnits,
          discountMinorUnits: Value(discountMinorUnits),
          status: const Value('active'),
        ),
      );
      await _database.paymentDao.insertInvoice(
        InvoicesCompanion.insert(
          invoiceNumber: 'INV-${DateTime.now().microsecondsSinceEpoch}-$id',
          memberId: memberId,
          subscriptionId: id,
          amountMinorUnits: plan.priceMinorUnits,
          discountMinorUnits: Value(discountMinorUnits),
          status: const Value('unpaid'),
        ),
      );
      return id;
    });
  }

  Future<int> renew({
    required int subscriptionId,
    int discountMinorUnits = 0,
    DateTime? requestedStartDate,
  }) async {
    final previous = await _database.subscriptionDao.getSubscriptionById(
      subscriptionId,
    );
    if (previous == null) throw StateError('Subscription not found.');
    if (previous.status == 'paused') {
      throw StateError('Resume a paused subscription before renewing it.');
    }
    final existingRenewal = await _database.subscriptionDao.getRenewalFor(
      previous.id,
    );
    if (existingRenewal != null) {
      throw StateError('A renewal already exists for this subscription.');
    }
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final nextStart =
        requestedStartDate ??
        (previous.endDate.isAfter(normalizedToday)
            ? previous.endDate
            : normalizedToday);
    return create(
      memberId: previous.memberId,
      planId: previous.planId,
      startDate: nextStart,
      discountMinorUnits: discountMinorUnits,
      renewedFromSubscriptionId: previous.id,
    );
  }

  Future<void> setStatus(int id, String status) async {
    const allowed = {'active', 'paused', 'cancelled', 'expired'};
    if (!allowed.contains(status)) throw ArgumentError.value(status, 'status');
    final existing = await _database.subscriptionDao.getSubscriptionById(id);
    if (existing == null) throw StateError('Subscription not found.');
    await _database.subscriptionDao.setStatus(id, status);
  }
}
