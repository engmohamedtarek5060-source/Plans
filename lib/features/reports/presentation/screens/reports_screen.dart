import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/kpi_card.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/expenses_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/expense_strings.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';
import 'package:saudiaaaa/features/reports/domain/business_report.dart';
import 'package:saudiaaaa/features/reports/presentation/reports_strings.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';

/// Management reports: sales, expenses and stock, each shown only to a role
/// that may read the underlying documents.
///
/// Built from the lists the app already loads, so it needs no report
/// endpoint and always agrees with the screens it summarises.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  /// Whether the signed-in role can see at least one report.
  static bool isAvailable(WidgetRef ref) {
    final policy = ref.watch(accessPolicyProvider);
    return policy.allows(ErpEntity.salesInvoice, ErpAction.list) ||
        policy.allows(ErpEntity.expenseClaim, ErpAction.list) ||
        policy.allows(ErpEntity.product, ErpAction.list);
  }

  static const int _months = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final policy = ref.watch(accessPolicyProvider);
    final showSales = policy.allows(ErpEntity.salesInvoice, ErpAction.list);
    final showExpenses = policy.allows(ErpEntity.expenseClaim, ErpAction.list);
    final showStock = policy.allows(ErpEntity.product, ErpAction.list);
    final now = DateTime.now();

    // Watched only when allowed: a role without the right never fires the
    // request (and never sees its 403).
    final sales = showSales
        ? ref.watch(salesControllerProvider).whenData(
              (s) => SalesReport.from(s.invoices, now: now, months: _months),
            )
        : null;
    final expenses = showExpenses
        ? ref.watch(expensesControllerProvider).whenData(
              (s) => ExpenseReport.from(s.expenses, now: now),
            )
        : null;
    final stock = showStock
        ? ref.watch(inventoryControllerProvider).whenData(
              (s) => InventoryReport.from(s.products),
            )
        : null;

    Future<void> refresh() async {
      await Future.wait([
        if (showSales) ref.read(salesControllerProvider.notifier).refresh(),
        if (showExpenses)
          ref.read(expensesControllerProvider.notifier).refresh(),
        if (showStock) ref.read(inventoryControllerProvider.notifier).refresh(),
      ]);
    }

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: AppSpacing.screenPadding,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              children: [
                const ComposerBackButton(),
                const SizedBox(height: AppSpacing.md),
                ScreenHeader(
                  title: ReportsStrings.title(isArabic),
                  subtitle: ReportsStrings.subtitle(isArabic),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (!showSales && !showExpenses && !showStock)
                  EmptyState(
                    title: ReportsStrings.noAccess(isArabic),
                    subtitle: ReportsStrings.subtitle(isArabic),
                    icon: Icons.lock_outline_rounded,
                  ),
                if (sales != null || expenses != null) ...[
                  SectionHeader(title: ReportsStrings.overview(isArabic)),
                  _Overview(
                    sales: sales?.valueOrNull,
                    expenses: expenses?.valueOrNull,
                    isArabic: isArabic,
                    locale: locale,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (sales != null) ...[
                  SectionHeader(
                    title: ReportsStrings.sales(isArabic),
                    subtitle: ReportsStrings.salesHint(isArabic),
                  ),
                  _Section<SalesReport>(
                    value: sales,
                    isArabic: isArabic,
                    onRetry: () => ref.invalidate(salesControllerProvider),
                    builder: (report) => _SalesSection(
                      report: report,
                      months: _months,
                      isArabic: isArabic,
                      locale: locale,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (expenses != null) ...[
                  SectionHeader(
                    title: ReportsStrings.expenses(isArabic),
                    subtitle: ReportsStrings.expensesHint(isArabic),
                  ),
                  _Section<ExpenseReport>(
                    value: expenses,
                    isArabic: isArabic,
                    onRetry: () => ref.invalidate(expensesControllerProvider),
                    builder: (report) => _ExpenseSection(
                      report: report,
                      isArabic: isArabic,
                      locale: locale,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (stock != null) ...[
                  SectionHeader(
                    title: ReportsStrings.inventory(isArabic),
                    subtitle: ReportsStrings.inventoryHint(isArabic),
                  ),
                  _Section<InventoryReport>(
                    value: stock,
                    isArabic: isArabic,
                    onRetry: () => ref.invalidate(inventoryControllerProvider),
                    builder: (report) => _StockSection(
                      report: report,
                      isArabic: isArabic,
                      locale: locale,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Loading, error or content for one report section.
class _Section<T> extends StatelessWidget {
  const _Section({
    required this.value,
    required this.isArabic,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T> value;
  final bool isArabic;
  final VoidCallback onRetry;
  final Widget Function(T report) builder;

  @override
  Widget build(BuildContext context) {
    // Keep showing the last figures while a pull-to-refresh reloads them.
    if (value.valueOrNull case final report?) return builder(report);
    if (value.hasError) {
      return ErrorState(
        message: describeError(value.error!, isArabic),
        retryLabel: AppStrings.retry(isArabic),
        onRetry: onRetry,
      );
    }
    return const KpiSkeletonGrid();
  }
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.sales,
    required this.expenses,
    required this.isArabic,
    required this.locale,
  });

  final SalesReport? sales;
  final ExpenseReport? expenses;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sales = this.sales;
    final expenses = this.expenses;
    final change = sales?.monthOverMonth;
    final net = (sales?.thisMonth ?? 0) - (expenses?.thisMonth ?? 0);

    return Column(
      children: [
        Row(
          children: [
            if (sales != null)
              Expanded(
                child: KpiCard(
                  title: ReportsStrings.salesThisMonth(isArabic),
                  value: Formatters.currency(sales.thisMonth, locale: locale),
                  icon: Icons.trending_up_rounded,
                  accentColor: colors.kpiRevenue,
                  trend: change == null
                      ? null
                      : Formatters.percent(change.abs(), locale: 'en'),
                  trendUp: change == null ? null : change >= 0,
                  compact: true,
                ),
              ),
            if (sales != null && expenses != null)
              const SizedBox(width: AppSpacing.sm),
            if (expenses != null)
              Expanded(
                child: KpiCard(
                  title: ReportsStrings.expensesThisMonth(isArabic),
                  value:
                      Formatters.currency(expenses.thisMonth, locale: locale),
                  icon: Icons.receipt_long_outlined,
                  accentColor: colors.kpiExpense,
                  compact: true,
                ),
              ),
          ],
        ),
        if (sales != null && expenses != null) ...[
          const SizedBox(height: AppSpacing.sm),
          KpiCard(
            title: ReportsStrings.netThisMonth(isArabic),
            value: Formatters.currency(net, locale: locale),
            icon: Icons.account_balance_wallet_outlined,
            accentColor: net >= 0 ? colors.kpiBalance : colors.error,
            compact: true,
          ),
        ],
        if (change != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              ReportsStrings.salesChange(
                isArabic,
                up: change >= 0,
                percent: Formatters.percent(change.abs(), locale: 'en'),
              ),
              style: TextStyle(color: colors.textTertiary, fontSize: 12),
            ),
          ),
        ],
      ],
    );
  }
}

class _SalesSection extends StatelessWidget {
  const _SalesSection({
    required this.report,
    required this.months,
    required this.isArabic,
    required this.locale,
  });

  final SalesReport report;
  final int months;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (report.billedCount == 0) {
      return _Note(text: ReportsStrings.noSales(isArabic));
    }
    final best = report.byMonth.fold<double>(
      0,
      (max, m) => m.amount > max ? m.amount : max,
    );
    final topAmount =
        report.topCustomers.isEmpty ? 0.0 : report.topCustomers.first.amount;
    final monthFormat = DateFormat.yMMM(locale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: KpiCard(
                title: ReportsStrings.unpaid(isArabic),
                value: Formatters.currency(report.unpaidTotal, locale: locale),
                icon: Icons.hourglass_bottom_rounded,
                accentColor: colors.warning,
                compact: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: KpiCard(
                title: ReportsStrings.overdue(isArabic),
                value:
                    Formatters.currency(report.overdueTotal, locale: locale),
                icon: Icons.warning_amber_rounded,
                accentColor: colors.error,
                compact: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${ReportsStrings.billedTotal(isArabic)}: '
          '${Formatters.currency(report.billedTotal, locale: locale)} · '
          '${ReportsStrings.invoices(isArabic, report.billedCount)} · '
          '${ReportsStrings.unpaid(isArabic)}: '
          '${ReportsStrings.invoices(isArabic, report.unpaidCount)}',
          style: TextStyle(color: colors.textTertiary, fontSize: 12),
        ),
        const SizedBox(height: AppSpacing.md),
        _Card(
          title: ReportsStrings.byMonth(isArabic, months),
          children: [
            // Newest month on top, where the eye starts.
            for (final m in report.byMonth.reversed)
              _ShareBar(
                label: monthFormat.format(m.month),
                amount: m.amount,
                share: best <= 0 ? 0 : m.amount / best,
                color: colors.kpiRevenue,
                locale: locale,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _Card(
          title: ReportsStrings.topCustomers(isArabic),
          children: [
            for (final c in report.topCustomers)
              _ShareBar(
                label: c.labelFor(isArabic),
                detail: ReportsStrings.invoices(isArabic, c.count),
                amount: c.amount,
                share: topAmount <= 0 ? 0 : c.amount / topAmount,
                color: AppColors.brandPrimary,
                locale: locale,
              ),
          ],
        ),
      ],
    );
  }
}

class _ExpenseSection extends StatelessWidget {
  const _ExpenseSection({
    required this.report,
    required this.isArabic,
    required this.locale,
  });

  final ExpenseReport report;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (report.total <= 0) {
      return _Note(text: ReportsStrings.noExpenses(isArabic));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: KpiCard(
                title: ReportsStrings.pending(isArabic),
                value: Formatters.currency(report.pendingTotal, locale: locale),
                icon: Icons.hourglass_top_rounded,
                accentColor: colors.warning,
                compact: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: KpiCard(
                title: ReportsStrings.awaitingPayout(isArabic),
                value: Formatters.currency(
                  report.awaitingPayoutTotal,
                  locale: locale,
                ),
                icon: Icons.payments_outlined,
                accentColor: AppColors.brandPrimary,
                compact: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${ReportsStrings.pending(isArabic)}: '
          '${ReportsStrings.claims(isArabic, report.pendingCount)} · '
          '${ReportsStrings.awaitingPayout(isArabic)}: '
          '${ReportsStrings.claims(isArabic, report.awaitingPayoutCount)} · '
          '${ReportsStrings.reimbursed(isArabic)}: '
          '${Formatters.currency(report.reimbursedTotal, locale: locale)}',
          style: TextStyle(color: colors.textTertiary, fontSize: 12),
        ),
        const SizedBox(height: AppSpacing.md),
        _Card(
          title: ReportsStrings.byCategory(isArabic),
          trailing: Formatters.currency(report.total, locale: locale),
          children: [
            for (final c in report.byCategory)
              _ShareBar(
                label: c.labelFor(isArabic),
                icon: ExpenseCategory.tryFromCode(c.key)?.icon,
                amount: c.amount,
                share: report.total <= 0 ? 0 : c.amount / report.total,
                showPercent: true,
                color: ExpenseCategory.tryFromCode(c.key)?.color ??
                    colors.kpiExpense,
                locale: locale,
              ),
          ],
        ),
      ],
    );
  }
}

class _StockSection extends StatelessWidget {
  const _StockSection({
    required this.report,
    required this.isArabic,
    required this.locale,
  });

  final InventoryReport report;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    if (report.trackedCount == 0) {
      return _Note(text: ReportsStrings.noStock(isArabic));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: KpiCard(
                title: ReportsStrings.costValue(isArabic),
                value: Formatters.currency(report.costValue, locale: locale),
                icon: Icons.inventory_2_outlined,
                accentColor: colors.kpiBalance,
                compact: true,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: KpiCard(
                title: ReportsStrings.expectedMargin(isArabic),
                value:
                    Formatters.currency(report.expectedMargin, locale: locale),
                icon: Icons.savings_outlined,
                accentColor: colors.kpiRevenue,
                compact: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${ReportsStrings.retailValue(isArabic)}: '
          '${Formatters.currency(report.retailValue, locale: locale)}',
          style: TextStyle(color: colors.textTertiary, fontSize: 12),
        ),
        const SizedBox(height: AppSpacing.md),
        _Card(
          title: ReportsStrings.valueByCategory(isArabic),
          children: [
            for (final c in report.byCategory)
              _ShareBar(
                label: c.labelFor(isArabic),
                amount: c.amount,
                share:
                    report.costValue <= 0 ? 0 : c.amount / report.costValue,
                showPercent: true,
                color: colors.kpiBalance,
                locale: locale,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _Card(
          title: ReportsStrings.reorder(isArabic),
          children: [
            if (report.reorder.isEmpty)
              Text(
                ReportsStrings.reorderNone(isArabic),
                style: TextStyle(color: colors.textSecondary),
              ),
            for (final p in report.reorder)
              _ReorderRow(product: p, isArabic: isArabic),
          ],
        ),
      ],
    );
  }
}

class _ReorderRow extends StatelessWidget {
  const _ReorderRow({required this.product, required this.isArabic});

  final Product product;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final out = product.status == StockStatus.outOfStock;
    final color = out ? colors.error : colors.warning;
    final unit = UnitOfMeasure.labelFor(product.unitOfMeasure, isArabic);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Icon(
            out ? Icons.remove_shopping_cart_outlined : Icons.trending_down,
            color: color,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.label(isArabic),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  ReportsStrings.onHand(
                    isArabic,
                    '${product.quantity} $unit',
                    '${product.minQuantity}',
                  ),
                  style: TextStyle(color: colors.textTertiary, fontSize: 12),
                ),
              ],
            ),
          ),
          if (out)
            Text(
              ReportsStrings.outOfStock(isArabic),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

/// A titled card holding a breakdown.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children, this.trailing});

  final String title;
  final String? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              if (trailing case final value?)
                Text(
                  value,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    );
  }
}

/// One row of a breakdown: label, amount and a bar for its share.
class _ShareBar extends StatelessWidget {
  const _ShareBar({
    required this.label,
    required this.amount,
    required this.share,
    required this.color,
    required this.locale,
    this.detail,
    this.icon,
    this.showPercent = false,
  });

  final String label;
  final String? detail;
  final IconData? icon;
  final double amount;

  /// 0–1: of the largest row, or of the total when [showPercent].
  final double share;
  final bool showPercent;
  final Color color;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final clamped = share.isFinite ? share.clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: color),
                const SizedBox(width: AppSpacing.xs),
              ],
              Expanded(
                child: Text(
                  detail == null ? label : '$label · $detail',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              if (showPercent) ...[
                Text(
                  Formatters.percent(clamped, locale: 'en'),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: colors.textTertiary, fontSize: 12),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(
                Formatters.currency(amount, locale: locale),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: clamped,
              minHeight: 6,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Text(
        text,
        style: TextStyle(color: context.appColors.textSecondary),
      ),
    );
  }
}
