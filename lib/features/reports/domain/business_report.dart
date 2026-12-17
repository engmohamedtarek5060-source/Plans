/// The management reports, worked out on the device from the lists the app
/// already loads (invoices, expense claims, products).
///
/// Pure Dart: no Flutter, no I/O, so every number here is unit-tested. The
/// screens only lay these figures out.
library;

import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';

/// One labelled amount in a breakdown (a customer, a category).
class ReportShare {
  const ReportShare({
    required this.key,
    required this.label,
    required this.labelAr,
    required this.amount,
    this.count = 0,
  });

  /// Stable identity: a customer name, a category code.
  final String key;
  final String label;
  final String labelAr;
  final double amount;

  /// How many documents (invoices, claims, products) make up [amount].
  final int count;

  String labelFor(bool isArabic) =>
      isArabic && labelAr.trim().isNotEmpty ? labelAr : label;

  ReportShare _plus(double more) => ReportShare(
        key: key,
        label: label,
        labelAr: labelAr,
        amount: amount + more,
        count: count + 1,
      );
}

/// A calendar month's total.
class MonthAmount {
  const MonthAmount(this.month, this.amount);

  /// The first day of the month.
  final DateTime month;
  final double amount;
}

bool _sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

double _sum<T>(Iterable<T> items, double Function(T) amount) =>
    items.fold<double>(0, (total, item) => total + amount(item));

/// Adds [amount] to the [key] entry of [into], creating it on first use.
void _accumulate(
  Map<String, ReportShare> into,
  String key,
  String label,
  String labelAr,
  double amount,
) {
  final current = into[key] ??
      ReportShare(key: key, label: label, labelAr: labelAr, amount: 0);
  into[key] = current._plus(amount);
}

List<ReportShare> _largestFirst(Iterable<ReportShare> shares) =>
    shares.toList()..sort((a, b) => b.amount.compareTo(a.amount));

/// Sales: what was billed, when, to whom, and what is still owed.
class SalesReport {
  const SalesReport({
    required this.thisMonth,
    required this.lastMonth,
    required this.billedTotal,
    required this.billedCount,
    required this.unpaidTotal,
    required this.unpaidCount,
    required this.overdueTotal,
    required this.overdueCount,
    required this.byMonth,
    required this.topCustomers,
  });

  factory SalesReport.from(
    List<Invoice> invoices, {
    required DateTime now,
    int months = 6,
    int topCustomers = 5,
  }) {
    final billed = invoices.where(isBilled).toList();
    double billedIn(DateTime month) =>
        _sum(billed.where((i) => _sameMonth(i.date, month)), (i) => i.amount);

    final unpaid = billed.where((i) => i.status != InvoiceStatus.paid);
    final overdue = unpaid.where((i) => i.status == InvoiceStatus.overdue);

    final customers = <String, ReportShare>{};
    for (final invoice in billed) {
      _accumulate(
        customers,
        invoice.customer,
        invoice.customer,
        invoice.customerAr,
        invoice.amount,
      );
    }

    return SalesReport(
      thisMonth: billedIn(now),
      lastMonth: billedIn(DateTime(now.year, now.month - 1)),
      billedTotal: _sum(billed, (i) => i.amount),
      billedCount: billed.length,
      unpaidTotal: _sum(unpaid, (i) => i.amount),
      unpaidCount: unpaid.length,
      overdueTotal: _sum(overdue, (i) => i.amount),
      overdueCount: overdue.length,
      byMonth: [
        // DateTime normalises month 0 and below into the previous year.
        for (var back = months - 1; back >= 0; back--)
          MonthAmount(
            DateTime(now.year, now.month - back),
            billedIn(DateTime(now.year, now.month - back)),
          ),
      ],
      topCustomers: _largestFirst(customers.values).take(topCustomers).toList(),
    );
  }

  /// Revenue that counts: posted (paid, part-paid, overdue included). A
  /// reversal document — posted, but negative — is left out together with
  /// the invoice it reverses (no longer posted), so the two net to zero, as
  /// on the server's dashboard.
  static bool isBilled(Invoice invoice) =>
      invoice.documentState == DocumentState.posted && invoice.amount > 0;

  final double thisMonth;
  final double lastMonth;
  final double billedTotal;
  final int billedCount;

  /// Posted invoices not settled in full, at their invoice value.
  final double unpaidTotal;
  final int unpaidCount;
  final double overdueTotal;
  final int overdueCount;

  /// Oldest month first, ending with the current one.
  final List<MonthAmount> byMonth;
  final List<ReportShare> topCustomers;

  /// This month against last month, or null when last month had no sales.
  double? get monthOverMonth =>
      lastMonth <= 0 ? null : (thisMonth - lastMonth) / lastMonth;
}

/// Expense claims: what was spent, on what, and what still waits.
class ExpenseReport {
  const ExpenseReport({
    required this.total,
    required this.thisMonth,
    required this.pendingTotal,
    required this.pendingCount,
    required this.awaitingPayoutTotal,
    required this.awaitingPayoutCount,
    required this.reimbursedTotal,
    required this.byCategory,
  });

  factory ExpenseReport.from(List<Expense> claims, {required DateTime now}) {
    // A rejected claim was never spent.
    final counted =
        claims.where((c) => c.status != ExpenseStatus.rejected).toList();
    final pending = counted.where((c) => c.status == ExpenseStatus.pending);
    final approved = counted.where((c) => c.status == ExpenseStatus.approved);
    final reimbursed =
        counted.where((c) => c.status == ExpenseStatus.reimbursed);

    final categories = <String, ReportShare>{};
    for (final claim in counted) {
      if (claim.lines.isEmpty) {
        _accumulate(categories, 'OTHER', 'Other', 'أخرى', claim.amount);
        continue;
      }
      for (final line in claim.lines) {
        final code = line.categoryCode.trim().toUpperCase();
        final known = line.category;
        _accumulate(
          categories,
          code,
          known?.labelEn ?? code,
          known?.labelAr ?? code,
          line.amount,
        );
      }
    }

    return ExpenseReport(
      total: _sum(counted, (c) => c.amount),
      thisMonth: _sum(
        counted.where((c) => _sameMonth(c.date, now)),
        (c) => c.amount,
      ),
      pendingTotal: _sum(pending, (c) => c.amount),
      pendingCount: pending.length,
      awaitingPayoutTotal: _sum(approved, (c) => c.amount),
      awaitingPayoutCount: approved.length,
      reimbursedTotal: _sum(reimbursed, (c) => c.amount),
      byCategory: _largestFirst(categories.values),
    );
  }

  /// Every claim except the rejected ones.
  final double total;
  final double thisMonth;
  final double pendingTotal;
  final int pendingCount;

  /// Approved, not yet paid out to the employee.
  final double awaitingPayoutTotal;
  final int awaitingPayoutCount;
  final double reimbursedTotal;

  /// Line totals per expense category (category code as the key), largest
  /// first.
  final List<ReportShare> byCategory;
}

/// Stock: what it is worth, where the value sits, and what to reorder.
class InventoryReport {
  const InventoryReport({
    required this.costValue,
    required this.retailValue,
    required this.trackedCount,
    required this.byCategory,
    required this.reorder,
  });

  factory InventoryReport.from(List<Product> products, {int reorderRows = 5}) {
    // Services are sold, never stocked.
    final tracked = products.where((p) => p.tracksStock).toList();
    double atCost(Product p) => p.costPrice > 0 ? p.costValue : p.totalValue;

    final categories = <String, ReportShare>{};
    for (final product in tracked) {
      final key = product.category.trim().isEmpty ? '—' : product.category;
      _accumulate(
        categories,
        key,
        key,
        product.categoryAr.trim().isEmpty ? key : product.categoryAr,
        atCost(product),
      );
    }

    final reorder = tracked
        .where((p) => p.status != StockStatus.inStock)
        .toList()
      // Out of stock first, then whatever is furthest below its reorder point.
      ..sort((a, b) {
        final outA = a.quantity <= 0 ? 0 : 1;
        final outB = b.quantity <= 0 ? 0 : 1;
        if (outA != outB) return outA.compareTo(outB);
        return (a.quantity - a.minQuantity)
            .compareTo(b.quantity - b.minQuantity);
      });

    return InventoryReport(
      costValue: _sum(tracked, atCost),
      retailValue: _sum(tracked, (p) => p.totalValue),
      trackedCount: tracked.length,
      byCategory: _largestFirst(categories.values),
      reorder: reorder.take(reorderRows).toList(),
    );
  }

  /// Stock on hand at cost (selling price where no cost is known).
  final double costValue;

  /// Stock on hand at selling price.
  final double retailValue;
  final int trackedCount;
  final List<ReportShare> byCategory;

  /// Out of stock or at/below the reorder point, most urgent first.
  final List<Product> reorder;

  /// What the stock would earn if sold at list price.
  double get expectedMargin => retailValue - costValue;
}
