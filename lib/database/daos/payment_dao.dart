import 'package:drift/drift.dart';

import '../app_database.dart';

part 'payment_dao.g.dart';

@DriftAccessor(tables: [Payments, Invoices, Members, Subscriptions, Refunds])
class PaymentDao extends DatabaseAccessor<AppDatabase>
    with _$PaymentDaoMixin {
  PaymentDao(super.db);

  Future<List<Payment>> getAllPayments() =>
      (select(payments)..orderBy([(t) => OrderingTerm.desc(t.paidAt)])).get();

  Stream<List<Payment>> watchAllPayments() =>
      (select(payments)..orderBy([(t) => OrderingTerm.desc(t.paidAt)])).watch();

  Future<List<Payment>> getMemberPayments(int memberId) =>
      (select(payments)
            ..where((t) => t.memberId.equals(memberId))
            ..orderBy([(t) => OrderingTerm.desc(t.paidAt)]))
          .get();

  Future<int> insertInvoice(InvoicesCompanion value) =>
      into(invoices).insert(value);

  Future<Invoice?> getInvoiceById(int id) =>
      (select(invoices)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<Invoice>> getAllInvoices() =>
      (select(invoices)..orderBy([(t) => OrderingTerm.desc(t.issuedAt)])).get();

  Future<int> insertPayment(PaymentsCompanion value) =>
      into(payments).insert(value);

  Future<bool> receiptNumberExists(String value) async =>
      (await (select(payments)..where((t) => t.receiptNumber.equals(value))).get()).isNotEmpty;

  Future<int> updateInvoiceStatus(int id, String status) =>
      (update(invoices)..where((t) => t.id.equals(id))).write(
        InvoicesCompanion(status: Value(status)),
      );


  Future<int> insertRefund(RefundsCompanion value) =>
      into(refunds).insert(value);

  Future<List<Refund>> getRefundsForPayment(int paymentId) =>
      (select(refunds)..where((t) => t.paymentId.equals(paymentId))
        ..orderBy([(t) => OrderingTerm.desc(t.processedAt)])).get();

  Future<List<Refund>> getAllRefunds() =>
      (select(refunds)..orderBy([(t) => OrderingTerm.desc(t.processedAt)])).get();

  Future<int> getPaymentRefundedTotal(int paymentId) async {
    final total = refunds.amountMinorUnits.sum();
    final query = selectOnly(refunds)
      ..addColumns([total])
      ..where(refunds.paymentId.equals(paymentId));
    return (await query.getSingle()).read(total) ?? 0;
  }

  Future<int> getInvoicePaidTotal(int invoiceId) async {
    final total = payments.amountMinorUnits.sum();
    final query = selectOnly(payments)
      ..addColumns([total])
      ..where(payments.invoiceId.equals(invoiceId) &
          payments.status.equals('completed'));
    return (await query.getSingle()).read(total) ?? 0;
  }
}
