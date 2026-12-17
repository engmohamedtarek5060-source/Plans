import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/app_chip.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/kpi_card.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/expenses_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/expense_strings.dart';
import 'package:saudiaaaa/features/expenses/presentation/screens/expense_detail_screen.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key, this.initialStatus});

  /// Opens on one status (e.g. pending, from "Approvals").
  final ExpenseStatus? initialStatus;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final status = widget.initialStatus;
    // Applied once the list has loaded (the controller is shared).
    Future<void>.microtask(() async {
      if (!mounted) return;
      try {
        await ref.read(expensesControllerProvider.future);
      } catch (_) {
        // The screen shows the error and its retry; nothing to filter.
        return;
      }
      if (mounted) {
        ref.read(expensesControllerProvider.notifier).setStatus(status);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final asyncExpenses = ref.watch(expensesControllerProvider);
    final canCreate =
        canOfferErpAction(ref, ErpEntity.expenseClaim, ErpAction.create);

    return Scaffold(
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'add-expense',
              onPressed: () => openErpAction(
                context,
                ref,
                ErpEntity.expenseClaim,
                ErpAction.create,
                isArabic: isArabic,
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(AppStrings.addExpense(isArabic)),
            )
          : null,
      body: PremiumBackground(
        child: SafeArea(
          child: asyncExpenses.when(
            loading: () => const Padding(
              padding: AppSpacing.screenPadding,
              child: KpiSkeletonGrid(),
            ),
            error: (error, stackTrace) => ErrorState(
              message: describeError(error, isArabic),
              retryLabel: AppStrings.retry(isArabic),
              onRetry: () =>
                  ref.read(expensesControllerProvider.notifier).refresh(),
            ),
            data: (state) => RefreshIndicator(
              onRefresh: () =>
                  ref.read(expensesControllerProvider.notifier).refresh(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: AppSpacing.screenPadding,
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                            style: IconButton.styleFrom(
                              backgroundColor: colors.inputFill,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ScreenHeader(
                          title: AppStrings.expensesTitle(isArabic),
                          subtitle: ExpenseStrings.listSubtitle(isArabic),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: KpiCard(
                                title: AppStrings.totalExpenses(isArabic),
                                value: Formatters.currency(
                                  state.total,
                                  locale: locale,
                                ),
                                icon: Icons.account_balance_wallet_outlined,
                                accentColor: colors.kpiExpense,
                                compact: true,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: KpiCard(
                                title: ExpenseStrings.pendingAmount(isArabic),
                                value: Formatters.currency(
                                  state.pendingTotal,
                                  locale: locale,
                                ),
                                icon: Icons.hourglass_top_rounded,
                                accentColor: colors.warning,
                                compact: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        CustomTextField(
                          controller: _searchController,
                          label: AppStrings.search(isArabic),
                          prefixIcon: Icons.search_rounded,
                          onChanged: ref
                              .read(expensesControllerProvider.notifier)
                              .setSearch,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final status in const <ExpenseStatus?>[
                                null,
                                ExpenseStatus.pending,
                                ExpenseStatus.approved,
                                ExpenseStatus.reimbursed,
                                ExpenseStatus.rejected,
                              ]) ...[
                                AppChip(
                                  label: status == null
                                      ? ExpenseStrings.all(isArabic)
                                      : status.label(isArabic),
                                  count: state.count(status),
                                  isSelected: state.status == status,
                                  onTap: () => ref
                                      .read(
                                        expensesControllerProvider.notifier,
                                      )
                                      .setStatus(status),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ]),
                    ),
                  ),
                  if (state.filteredExpenses.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        title: AppStrings.emptyTitle(isArabic),
                        subtitle: AppStrings.emptySubtitle(isArabic),
                        icon: Icons.receipt_outlined,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: AppSpacing.screenPadding.copyWith(top: 0),
                      sliver: SliverList.separated(
                        itemCount: state.filteredExpenses.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) => _ExpenseCard(
                          expense: state.filteredExpenses[index],
                          isArabic: isArabic,
                          locale: locale,
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.only(bottom: canCreate ? 96 : 24),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    required this.expense,
    required this.isArabic,
    required this.locale,
  });

  final Expense expense;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final category = ExpenseCategory.tryFromCode(
      expense.lines.isEmpty ? null : expense.lines.first.categoryCode,
    );
    final accent = category?.color ?? colors.kpiExpense;
    final statusColor = expenseStatusColor(expense.status, colors);
    final id = expense.recordId;
    final lineCount = expense.lines.length;

    return AppCard(
      onTap: id == null
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ExpenseDetailScreen(claimId: id),
                ),
              ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.2),
                  accent.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              category?.icon ?? Icons.receipt_long_outlined,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? expense.titleAr : expense.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: colors.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    expense.id,
                    if (lineCount > 0)
                      ExpenseStrings.linesCount(isArabic, lineCount),
                    Formatters.date(expense.date, locale: locale),
                  ].join(' · '),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Formatters.currency(expense.amount, locale: locale),
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
              ),
              const SizedBox(height: 4),
              StatusBadge(
                label: expense.status == ExpenseStatus.unknown
                    ? (isArabic
                        ? expense.paymentMethodAr
                        : expense.paymentMethod)
                    : expense.status.label(isArabic),
                color: statusColor,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
