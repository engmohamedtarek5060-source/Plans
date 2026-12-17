import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/reports/domain/business_report.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';

void main() {
  final now = DateTime(2026, 1, 20, 9);

  Invoice invoice(
    String customer,
    DateTime date,
    double amount, {
    DocumentState state = DocumentState.posted,
    InvoiceStatus status = InvoiceStatus.paid,
  }) =>
      Invoice(
        rawId: 1,
        id: 'INV',
        customer: customer,
        customerAr: customer,
        date: date,
        amount: amount,
        status: status,
        itemCount: 1,
        documentState: state,
      );

  group('SalesReport', () {
    final report = SalesReport.from(
      [
        invoice('A', DateTime(2026, 1, 5), 1000),
        invoice('B', DateTime(2026, 1, 9), 500, status: InvoiceStatus.pending),
        invoice('A', DateTime(2025, 12, 28), 800,
            status: InvoiceStatus.overdue),
        invoice('C', DateTime(2025, 8, 1), 300),
        // Not revenue: a draft, a reversed invoice and its reversal.
        invoice('D', DateTime(2026, 1, 10), 9999,
            state: DocumentState.draft),
        invoice('E', DateTime(2026, 1, 3), 400,
            state: DocumentState.reversed),
        invoice('E', DateTime(2026, 1, 4), -400),
      ],
      now: now,
    );

    test('counts posted revenue only, by month', () {
      expect(report.thisMonth, 1500);
      expect(report.lastMonth, 800);
      expect(report.billedTotal, 2600);
      expect(report.billedCount, 4);
      expect(report.monthOverMonth, closeTo(0.875, 1e-9));
    });

    test('six months back across the new year, oldest first', () {
      expect(report.byMonth.map((m) => '${m.month.year}-${m.month.month}'), [
        '2025-8',
        '2025-9',
        '2025-10',
        '2025-11',
        '2025-12',
        '2026-1',
      ]);
      expect(report.byMonth.first.amount, 300);
      expect(report.byMonth.last.amount, 1500);
    });

    test('what is still owed, and the biggest customers', () {
      expect(report.unpaidTotal, 1300);
      expect(report.unpaidCount, 2);
      expect(report.overdueTotal, 800);
      expect(report.overdueCount, 1);
      expect(report.topCustomers.map((c) => c.key), ['A', 'B', 'C']);
      expect(report.topCustomers.first.amount, 1800);
      expect(report.topCustomers.first.count, 2);
    });

    test('no month-over-month figure without last month', () {
      final fresh = SalesReport.from(
        [invoice('A', DateTime(2026, 1, 2), 10)],
        now: now,
      );
      expect(fresh.monthOverMonth, isNull);
    });
  });

  group('ExpenseReport', () {
    Expense claim(
      ExpenseStatus status,
      DateTime date,
      List<(String, double)> lines,
    ) =>
        Expense(
          id: 'EC',
          title: '',
          titleAr: '',
          category: '',
          categoryAr: '',
          amount: lines.fold<double>(0, (s, l) => s + l.$2),
          date: date,
          paymentMethod: '',
          paymentMethodAr: '',
          status: status,
          lines: [
            for (final (code, amount) in lines)
              ExpenseLine(
                categoryCode: code,
                description: 'x',
                amount: amount,
                date: date,
              ),
          ],
        );

    final report = ExpenseReport.from(
      [
        claim(ExpenseStatus.pending, DateTime(2026, 1, 15), [
          ('TRAVEL', 800),
          ('MEALS', 100),
        ]),
        claim(ExpenseStatus.approved, DateTime(2026, 1, 2), [('TRAVEL', 200)]),
        claim(ExpenseStatus.reimbursed, DateTime(2025, 12, 2), [
          ('SUPPLIES', 300),
        ]),
        claim(ExpenseStatus.rejected, DateTime(2026, 1, 3), [('MEALS', 5000)]),
      ],
      now: now,
    );

    test('leaves rejected claims out of every figure', () {
      expect(report.total, 1400);
      expect(report.thisMonth, 1100);
      expect(report.pendingTotal, 900);
      expect(report.pendingCount, 1);
      expect(report.awaitingPayoutTotal, 200);
      expect(report.reimbursedTotal, 300);
    });

    test('totals lines per category, largest first, with labels', () {
      expect(report.byCategory.map((c) => (c.key, c.amount)), [
        ('TRAVEL', 1000.0),
        ('SUPPLIES', 300.0),
        ('MEALS', 100.0),
      ]);
      expect(report.byCategory.first.labelFor(true), 'سفر');
      expect(report.byCategory.first.labelFor(false), 'Travel');
    });
  });

  group('InventoryReport', () {
    Product product(
      String id, {
      required int quantity,
      required int min,
      required double price,
      double cost = 0,
      String category = 'Materials',
      bool tracksStock = true,
    }) =>
        Product(
          id: id,
          name: 'P$id',
          nameAr: '',
          sku: id,
          quantity: quantity,
          minQuantity: min,
          unitPrice: price,
          costPrice: cost,
          category: category,
          categoryAr: category == 'Materials' ? 'مواد' : '',
          tracksStock: tracksStock,
        );

    final report = InventoryReport.from([
      product('1', quantity: 100, min: 10, price: 20, cost: 15),
      product('2', quantity: 4, min: 10, price: 50, cost: 40),
      product('3', quantity: 0, min: 5, price: 10, category: 'Paint'),
      product('4', quantity: 9, min: 10, price: 5, cost: 4),
      product('5', quantity: 0, min: 0, price: 900, tracksStock: false),
    ]);

    test('values stock at cost, falling back to price, services left out', () {
      expect(report.trackedCount, 4);
      expect(report.costValue, 100 * 15 + 4 * 40 + 0 + 9 * 4);
      expect(report.retailValue, 100 * 20 + 4 * 50 + 0 + 9 * 5);
      expect(report.expectedMargin, report.retailValue - report.costValue);
    });

    test('groups by category with the Arabic label', () {
      expect(report.byCategory.first.key, 'Materials');
      expect(report.byCategory.first.labelFor(true), 'مواد');
      expect(report.byCategory.last.labelFor(true), 'Paint');
    });

    test('reorder list: out of stock first, then furthest below', () {
      expect(report.reorder.map((p) => p.id), ['3', '2', '4']);
    });
  });
}
