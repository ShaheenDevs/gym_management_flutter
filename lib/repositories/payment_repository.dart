import 'package:drift/drift.dart';

import '../database/app_database.dart';

class LocalPaymentRepository {
  LocalPaymentRepository(this._database);

  final AppDatabase _database;

  Future<List<Payment>> getAll() => _database.paymentDao.getAllPayments();

  Future<List<Invoice>> getInvoices() => _database.paymentDao.getAllInvoices();

  Future<int> recordPayment({
    required int invoiceId,
    required int amountMinorUnits,
    required String paymentMethod,
    String? reference,
    String? notes,
  }) async {
    if (amountMinorUnits <= 0) {
      throw ArgumentError.value(
        amountMinorUnits,
        'amountMinorUnits',
        'Payment must be greater than zero.',
      );
    }
    const methods = {'cash', 'card', 'bank_transfer', 'online', 'other'};
    if (!methods.contains(paymentMethod)) {
      throw ArgumentError.value(paymentMethod, 'paymentMethod');
    }

    return _database.transaction(() async {
      final invoice = await _database.paymentDao.getInvoiceById(invoiceId);
      if (invoice == null) throw StateError('Invoice not found.');
      final due = invoice.amountMinorUnits - invoice.discountMinorUnits;
      final paid = await _database.paymentDao.getInvoicePaidTotal(invoiceId);
      final remaining = due - paid;
      if (remaining <= 0) throw StateError('Invoice is already paid.');
      if (amountMinorUnits > remaining) {
        throw ArgumentError.value(
          amountMinorUnits,
          'amountMinorUnits',
          'Payment cannot exceed the remaining balance.',
        );
      }

      final now = DateTime.now();
      final receipt = 'RCP-${now.microsecondsSinceEpoch}';
      if (await _database.paymentDao.receiptNumberExists(receipt)) {
        throw StateError('Could not generate a unique receipt number.');
      }
      final id = await _database.paymentDao.insertPayment(
        PaymentsCompanion.insert(
          memberId: invoice.memberId,
          subscriptionId: Value(invoice.subscriptionId),
          invoiceId: Value(invoiceId),
          receiptNumber: Value(receipt),
          amountMinorUnits: amountMinorUnits,
          paymentMethod: Value(paymentMethod),
          status: const Value('completed'),
          reference: reference == null || reference.trim().isEmpty
              ? const Value.absent()
              : Value(reference.trim()),
          notes: notes == null || notes.trim().isEmpty
              ? const Value.absent()
              : Value(notes.trim()),
          paidAt: Value(now),
        ),
      );
      final newPaid = paid + amountMinorUnits;
      await _database.paymentDao.updateInvoiceStatus(
        invoiceId,
        newPaid >= due ? 'paid' : 'partial',
      );
      return id;
    });
  }

  Future<int> remainingBalance(int invoiceId) async {
    final invoice = await _database.paymentDao.getInvoiceById(invoiceId);
    if (invoice == null) throw StateError('Invoice not found.');
    final paid = await _database.paymentDao.getInvoicePaidTotal(invoiceId);
    return invoice.amountMinorUnits - invoice.discountMinorUnits - paid;
  }
}
