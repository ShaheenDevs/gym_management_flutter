import 'dart:typed_data';

import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../database/app_database.dart';

class FinanceDocumentService {
  FinanceDocumentService(this._database);

  final AppDatabase _database;

  Future<Uint8List> buildInvoicePdf(Invoice invoice) async {
    final member = await (_database.select(
      _database.members,
    )..where((row) => row.id.equals(invoice.memberId))).getSingle();
    final subscription = await (_database.select(
      _database.subscriptions,
    )..where((row) => row.id.equals(invoice.subscriptionId))).getSingle();
    final plan = await (_database.select(
      _database.membershipPlans,
    )..where((row) => row.id.equals(subscription.planId))).getSingle();
    final settings = await (_database.select(
      _database.gymSettings,
    )..limit(1)).getSingleOrNull();
    final payments = await _database.paymentDao.getAllPayments();
    final invoicePayments = payments
        .where(
          (payment) =>
              payment.invoiceId == invoice.id && payment.status == 'completed',
        )
        .toList();
    final paid = invoicePayments.fold<int>(
      0,
      (total, payment) => total + payment.amountMinorUnits,
    );
    final total = invoice.amountMinorUnits - invoice.discountMinorUnits;
    final currency = settings?.currencyCode ?? plan.currencyCode;

    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _businessHeader(settings?.gymName ?? 'Gym Management'),
            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _label('BILL TO'),
                    pw.Text(
                      member.fullName,
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(member.phone),
                    if (member.email != null) pw.Text(member.email!),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'INVOICE',
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(invoice.invoiceNumber),
                    pw.Text('Issued: ${_date(invoice.issuedAt)}'),
                    pw.Text('Status: ${invoice.status.toUpperCase()}'),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 28),
            _dataTable([
              ['Description', 'Amount'],
              [
                '${plan.name} membership (${plan.durationDays} days)',
                _money(invoice.amountMinorUnits, currency),
              ],
              ['Discount', '- ${_money(invoice.discountMinorUnits, currency)}'],
            ]),
            pw.SizedBox(height: 16),
            _totalRow('Invoice total', total, currency),
            _totalRow('Amount paid', paid, currency),
            _totalRow('Balance due', total - paid, currency, emphasize: true),
            pw.SizedBox(height: 28),
            _label('PAYMENT HISTORY'),
            if (invoicePayments.isEmpty)
              pw.Text('No payments recorded.')
            else
              _dataTable([
                ['Receipt', 'Date', 'Method', 'Amount'],
                ...invoicePayments.map(
                  (payment) => [
                    payment.receiptNumber ?? 'Payment #${payment.id}',
                    _date(payment.paidAt),
                    payment.paymentMethod,
                    _money(payment.amountMinorUnits, currency),
                  ],
                ),
              ]),
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey400),
            pw.Text(
              'Thank you for your business.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<Uint8List> buildReceiptPdf(Payment payment) async {
    final member = await (_database.select(
      _database.members,
    )..where((row) => row.id.equals(payment.memberId))).getSingle();
    final settings = await (_database.select(
      _database.gymSettings,
    )..limit(1)).getSingleOrNull();
    Invoice? invoice;
    if (payment.invoiceId != null) {
      invoice = await _database.paymentDao.getInvoiceById(payment.invoiceId!);
    }
    final currency = settings?.currencyCode ?? 'PKR';
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _businessHeader(settings?.gymName ?? 'Gym Management'),
            pw.SizedBox(height: 34),
            pw.Center(
              child: pw.Text(
                'PAYMENT RECEIPT',
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 24),
            _dataTable([
              [
                'Receipt number',
                payment.receiptNumber ?? 'Payment #${payment.id}',
              ],
              ['Date', _date(payment.paidAt)],
              ['Received from', member.fullName],
              ['Member phone', member.phone],
              ['Payment method', payment.paymentMethod.replaceAll('_', ' ')],
              ['Reference', payment.reference ?? '—'],
              ['Invoice', invoice?.invoiceNumber ?? 'Not linked'],
              ['Payment status', payment.status.toUpperCase()],
            ]),
            pw.SizedBox(height: 24),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                border: pw.Border.all(color: PdfColors.grey400),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _label('AMOUNT RECEIVED'),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    _money(payment.amountMinorUnits, currency),
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Text(
              'This receipt confirms the payment recorded by the gym.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 30),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Container(
                  width: 150,
                  padding: const pw.EdgeInsets.only(top: 8),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: PdfColors.grey700),
                    ),
                  ),
                  child: pw.Text(
                    'Authorized signature',
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<void> printInvoice(Invoice invoice) async {
    final bytes = await buildInvoicePdf(invoice);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> printReceipt(Payment payment) async {
    final bytes = await buildReceiptPdf(payment);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  pw.Widget _businessHeader(String name) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        name,
        style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        'OFFLINE GYM MANAGEMENT',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
      ),
    ],
  );

  pw.Widget _label(String value) => pw.Text(
    value,
    style: pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.grey700,
    ),
  );

  pw.Widget _dataTable(List<List<String>> rows) => pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey300),
    children: rows.indexed.map((entry) {
      final isHeader = entry.$1 == 0;
      return pw.TableRow(
        decoration: isHeader
            ? const pw.BoxDecoration(color: PdfColors.grey200)
            : null,
        children: entry.$2
            .map(
              (value) => pw.Padding(
                padding: const pw.EdgeInsets.all(9),
                child: pw.Text(
                  value,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: isHeader
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
            )
            .toList(),
      );
    }).toList(),
  );

  pw.Widget _totalRow(
    String label,
    int amount,
    String currency, {
    bool emphasize = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.SizedBox(
          width: 125,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: emphasize ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
        pw.SizedBox(
          width: 105,
          child: pw.Text(
            _money(amount, currency),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: emphasize ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );

  String _money(int minor, String currency) =>
      '$currency ${(minor / 100).toStringAsFixed(2)}';

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';
}
