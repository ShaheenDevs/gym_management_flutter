import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/payment_repository.dart';
import 'package:gym_management_flutter/repositories/subscription_repository.dart';

void main() {
  late AppDatabase database;
  late LocalSubscriptionRepository subscriptions;
  late LocalPaymentRepository payments;
  late int memberId;
  late int planId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    subscriptions = LocalSubscriptionRepository(database);
    payments = LocalPaymentRepository(database);
    memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'GYM-TEST-001',
            fullName: 'Test Member',
            phone: '03000000000',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
    planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly',
            durationDays: 30,
            priceMinorUnits: 100000,
          ),
        );
  });

  tearDown(() async => database.close());

  test('creates subscription and unpaid invoice atomically', () async {
    final id = await subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime(2026, 1, 1),
      discountMinorUnits: 10000,
    );
    final saved = await database.subscriptionDao.getSubscriptionById(id);
    final invoices = await payments.getInvoices();
    expect(saved, isNotNull);
    expect(saved!.endDate, DateTime(2026, 1, 31));
    expect(saved.priceMinorUnits, 100000);
    expect(saved.discountMinorUnits, 10000);
    expect(invoices, hasLength(1));
    expect(invoices.single.amountMinorUnits, 100000);
    expect(invoices.single.discountMinorUnits, 10000);
    expect(invoices.single.status, 'unpaid');
  });

  test('records partial and final payments with unique receipts', () async {
    await subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime(2026, 1, 1),
    );
    final invoice = (await payments.getInvoices()).single;
    final first = await payments.recordPayment(
      invoiceId: invoice.id,
      amountMinorUnits: 40000,
      paymentMethod: 'cash',
    );
    expect(await payments.remainingBalance(invoice.id), 60000);
    expect((await payments.getInvoices()).single.status, 'partial');
    final second = await payments.recordPayment(
      invoiceId: invoice.id,
      amountMinorUnits: 60000,
      paymentMethod: 'bank_transfer',
      reference: 'BANK-REF-01',
    );
    expect(await payments.remainingBalance(invoice.id), 0);
    expect((await payments.getInvoices()).single.status, 'paid');
    final records = await payments.getAll();
    expect(records, hasLength(2));
    expect(records.map((item) => item.id), containsAll([first, second]));
    expect(records.map((item) => item.receiptNumber).toSet(), hasLength(2));
    expect(
      records.every((item) => item.receiptNumber!.startsWith('RCP-')),
      isTrue,
    );
  });

  test('rejects overpayment and payment against a paid invoice', () async {
    await subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime(2026, 1, 1),
    );
    final invoice = (await payments.getInvoices()).single;
    await expectLater(
      payments.recordPayment(
        invoiceId: invoice.id,
        amountMinorUnits: 100001,
        paymentMethod: 'cash',
      ),
      throwsArgumentError,
    );
    await payments.recordPayment(
      invoiceId: invoice.id,
      amountMinorUnits: 100000,
      paymentMethod: 'cash',
    );
    await expectLater(
      payments.recordPayment(
        invoiceId: invoice.id,
        amountMinorUnits: 1,
        paymentMethod: 'cash',
      ),
      throwsStateError,
    );
  });

  test('rejects archived members', () async {
    await (database.update(database.members)
          ..where((t) => t.id.equals(memberId)))
        .write(const MembersCompanion(status: Value('archived')));
    await expectLater(
      subscriptions.create(
        memberId: memberId,
        planId: planId,
        startDate: DateTime(2026, 1, 1),
      ),
      throwsStateError,
    );
  });
  test('creates a linked renewal and a new invoice', () async {
    final originalId = await subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime.now(),
    );
    final original = await database.subscriptionDao.getSubscriptionById(
      originalId,
    );
    final renewedId = await subscriptions.renew(subscriptionId: originalId);
    final renewed = await database.subscriptionDao.getSubscriptionById(
      renewedId,
    );
    expect(renewed, isNotNull);
    expect(renewed!.renewedFromSubscriptionId, originalId);
    expect(renewed.startDate, original!.endDate);
    expect((await payments.getInvoices()), hasLength(2));
    await expectLater(
      subscriptions.renew(subscriptionId: originalId),
      throwsStateError,
    );
  });
}
