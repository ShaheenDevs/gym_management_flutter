import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/payment_repository.dart';
import 'package:gym_management_flutter/repositories/refund_repository.dart';
import 'package:gym_management_flutter/repositories/subscription_repository.dart';

void main() {
  late AppDatabase database;
  late LocalPaymentRepository payments;
  late LocalRefundRepository refunds;
  late int invoiceId;
  late int paymentId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    payments = LocalPaymentRepository(database);
    refunds = LocalRefundRepository(database);
    final memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'REFUND-001',
            fullName: 'Refund Test Member',
            phone: '03000000000',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 100000,
          ),
        );
    await LocalSubscriptionRepository(database).create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime(2026, 1, 1),
    );
    invoiceId = (await payments.getInvoices()).single.id;
    paymentId = await payments.recordPayment(
      invoiceId: invoiceId,
      amountMinorUnits: 100000,
      paymentMethod: 'cash',
    );
  });

  tearDown(() async => database.close());

  test('records a partial refund and recalculates invoice balance', () async {
    final refundId = await refunds.recordRefund(
      paymentId: paymentId,
      amountMinorUnits: 25000,
      reason: 'Customer overpayment',
    );
    expect(refundId, greaterThan(0));
    expect(await refunds.refundableBalance(paymentId), 75000);
    expect(await payments.remainingBalance(invoiceId), 25000);
    expect((await payments.getInvoices()).single.status, 'partial');
    expect(await refunds.getForPayment(paymentId), hasLength(1));
    await payments.recordPayment(
      invoiceId: invoiceId,
      amountMinorUnits: 25000,
      paymentMethod: 'cash',
    );
    expect(await payments.remainingBalance(invoiceId), 0);
    expect((await payments.getInvoices()).single.status, 'paid');
  });

  test('records a full refund and marks invoice refunded', () async {
    await refunds.recordRefund(
      paymentId: paymentId,
      amountMinorUnits: 100000,
      reason: 'Membership cancelled',
    );
    expect(await refunds.refundableBalance(paymentId), 0);
    expect((await payments.getInvoices()).single.status, 'refunded');
  });

  test('rejects refunds above the remaining refundable amount', () async {
    await refunds.recordRefund(
      paymentId: paymentId,
      amountMinorUnits: 60000,
      reason: 'Partial refund',
    );
    await expectLater(
      refunds.recordRefund(
        paymentId: paymentId,
        amountMinorUnits: 40001,
        reason: 'Excess refund',
      ),
      throwsArgumentError,
    );
  });

  test('requires a non-empty refund reason', () async {
    await expectLater(
      refunds.recordRefund(
        paymentId: paymentId,
        amountMinorUnits: 1000,
        reason: '   ',
      ),
      throwsArgumentError,
    );
  });
}
