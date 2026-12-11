import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/payment_repository.dart';
import 'package:gym_management_flutter/repositories/refund_repository.dart';
import 'package:gym_management_flutter/repositories/subscription_repository.dart';
import 'package:stacked/stacked.dart';

class FinanceViewModel extends BaseViewModel {
  FinanceViewModel()
    : _subscriptions = locator<LocalSubscriptionRepository>(),
      _payments = locator<LocalPaymentRepository>(),
      _refunds = LocalRefundRepository(locator<AppDatabase>()),
      _database = locator<AppDatabase>(),
      _session = locator<AuthSessionService>();

  final LocalSubscriptionRepository _subscriptions;
  final LocalPaymentRepository _payments;
  final LocalRefundRepository _refunds;
  final AppDatabase _database;
  final AuthSessionService _session;

  List<Subscription> subscriptions = [];
  List<Invoice> invoices = [];
  List<Payment> payments = [];
  List<Refund> refunds = [];
  List<Member> members = [];
  List<MembershipPlan> plans = [];
  String? errorMessage;

  bool get canManage => _session.can(AppPermission.managePayments);

  Future<void> initialise() async {
    if (!canManage) {
      errorMessage =
          'You do not have permission to manage subscriptions or payments.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      final results = await Future.wait([
        _subscriptions.getAll(),
        _payments.getInvoices(),
        _payments.getAll(),
        _database.memberDao.getAllMembers(status: 'active'),
        _database.membershipPlanDao.getActivePlans(),
        _refunds.getAll(),
      ]);
      subscriptions = results[0] as List<Subscription>;
      invoices = results[1] as List<Invoice>;
      payments = results[2] as List<Payment>;
      members = results[3] as List<Member>;
      plans = results[4] as List<MembershipPlan>;
      refunds = results[5] as List<Refund>;
    } catch (_) {
      errorMessage = 'Finance records could not be loaded.';
    } finally {
      setBusy(false);
    }
  }

  Future<void> createSubscription({
    required int memberId,
    required int planId,
    required DateTime startDate,
    required int discountMinorUnits,
  }) async {
    if (!canManage) throw StateError('Payment management is not permitted.');
    await _subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: startDate,
      discountMinorUnits: discountMinorUnits,
    );
    await initialise();
  }

  Future<void> renewSubscription({
    required int subscriptionId,
    int discountMinorUnits = 0,
  }) async {
    if (!canManage) throw StateError('Payment management is not permitted.');
    await _subscriptions.renew(
      subscriptionId: subscriptionId,
      discountMinorUnits: discountMinorUnits,
    );
    await initialise();
  }

  Future<void> recordPayment({
    required int invoiceId,
    required int amountMinorUnits,
    required String paymentMethod,
    String? reference,
  }) async {
    if (!canManage) throw StateError('Payment management is not permitted.');
    await _payments.recordPayment(
      invoiceId: invoiceId,
      amountMinorUnits: amountMinorUnits,
      paymentMethod: paymentMethod,
      reference: reference,
    );
    await initialise();
  }

  Future<void> recordRefund({
    required int paymentId,
    required int amountMinorUnits,
    required String reason,
  }) async {
    if (!canManage) throw StateError('Payment management is not permitted.');
    await _refunds.recordRefund(
      paymentId: paymentId,
      amountMinorUnits: amountMinorUnits,
      reason: reason,
    );
    await initialise();
  }

  Future<int> refundableBalance(int paymentId) =>
      _refunds.refundableBalance(paymentId);

  Future<int> remainingBalance(int invoiceId) =>
      _payments.remainingBalance(invoiceId);

  String memberName(int memberId) {
    for (final member in members) {
      if (member.id == memberId) return member.fullName;
    }
    return 'Member #$memberId';
  }
}
