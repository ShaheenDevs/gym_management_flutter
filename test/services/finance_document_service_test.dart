import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/payment_repository.dart';
import 'package:gym_management_flutter/repositories/subscription_repository.dart';
import 'package:gym_management_flutter/services/finance_document_service.dart';

void main() {
  late AppDatabase database;
  late int memberId;
  late int invoiceId;
  late int paymentId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'DOC-001',
            fullName: 'Document Test Member',
            phone: '03001234567',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
    final planId = await database
        .into(database.membershipPlans)
        .insert(
          MembershipPlansCompanion.insert(
            name: 'Monthly Fitness',
            durationDays: 30,
            priceMinorUnits: 100000,
          ),
        );
    final subscriptions = LocalSubscriptionRepository(database);
    final payments = LocalPaymentRepository(database);
    await subscriptions.create(
      memberId: memberId,
      planId: planId,
      startDate: DateTime(2026, 1, 1),
    );
    invoiceId = (await payments.getInvoices()).single.id;
    paymentId = await payments.recordPayment(
      invoiceId: invoiceId,
      amountMinorUnits: 25000,
      paymentMethod: 'cash',
    );
  });

  tearDown(() async => database.close());

  test('builds a readable invoice PDF document', () async {
    final invoice = await database.paymentDao.getInvoiceById(invoiceId);
    final bytes = await FinanceDocumentService(
      database,
    ).buildInvoicePdf(invoice!);
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('builds a readable payment receipt PDF document', () async {
    final payment = (await database.paymentDao.getAllPayments()).singleWhere(
      (row) => row.id == paymentId,
    );
    final bytes = await FinanceDocumentService(
      database,
    ).buildReceiptPdf(payment);
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });
}
