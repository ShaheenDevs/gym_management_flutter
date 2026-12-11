import '../database/app_database.dart';

class LocalRefundRepository {
  LocalRefundRepository(this._database);

  final AppDatabase _database;

  Future<int> recordRefund({
    required int paymentId,
    required int amountMinorUnits,
    required String reason,
  }) async {
    if (amountMinorUnits <= 0) {
      throw ArgumentError.value(
        amountMinorUnits,
        'amountMinorUnits',
        'Refund must be greater than zero.',
      );
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError.value(
        reason,
        'reason',
        'A refund reason is required.',
      );
    }

    return _database.transaction(() async {
      final payments = await _database.paymentDao.getAllPayments();
      final matches = payments.where((row) => row.id == paymentId);
      if (matches.isEmpty) throw StateError('Payment not found.');
      final payment = matches.first;
      if (payment.status != 'completed') {
        throw StateError('Only completed payments can be refunded.');
      }
      final alreadyRefunded = await _database.paymentDao
          .getPaymentRefundedTotal(paymentId);
      final refundable = payment.amountMinorUnits - alreadyRefunded;
      if (amountMinorUnits > refundable) {
        throw ArgumentError.value(
          amountMinorUnits,
          'amountMinorUnits',
          'Refund cannot exceed the unrefunded payment amount.',
        );
      }

      final refundId = await _database.paymentDao.insertRefund(
        RefundsCompanion.insert(
          paymentId: paymentId,
          amountMinorUnits: amountMinorUnits,
          reason: cleanReason,
        ),
      );

      if (payment.invoiceId != null) {
        final invoice = await _database.paymentDao.getInvoiceById(
          payment.invoiceId!,
        );
        if (invoice != null) {
          final invoicePayments = payments.where(
            (row) => row.invoiceId == invoice.id && row.status == 'completed',
          );
          var netPaid = 0;
          for (final row in invoicePayments) {
            final refunded = await _database.paymentDao.getPaymentRefundedTotal(
              row.id,
            );
            netPaid += row.amountMinorUnits - refunded;
          }
          final due = invoice.amountMinorUnits - invoice.discountMinorUnits;
          final status = netPaid <= 0
              ? 'refunded'
              : netPaid >= due
              ? 'paid'
              : 'partial';
          await _database.paymentDao.updateInvoiceStatus(invoice.id, status);
        }
      }
      return refundId;
    });
  }

  Future<List<Refund>> getAll() => _database.paymentDao.getAllRefunds();

  Future<List<Refund>> getForPayment(int paymentId) =>
      _database.paymentDao.getRefundsForPayment(paymentId);

  Future<int> refundableBalance(int paymentId) async {
    final payments = await _database.paymentDao.getAllPayments();
    final matches = payments.where((row) => row.id == paymentId);
    if (matches.isEmpty) throw StateError('Payment not found.');
    final payment = matches.first;
    final refunded = await _database.paymentDao.getPaymentRefundedTotal(
      paymentId,
    );
    return payment.amountMinorUnits - refunded;
  }
}
