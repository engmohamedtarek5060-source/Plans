import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/repositories/expenses_repository.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/add_expense_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/expenses_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/expense_strings.dart';

/// One expense claim: its lines, totals per category, who filed and decided
/// it — and, for whoever may, approve / reject / pay out.
class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({super.key, required this.claimId});

  final int claimId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final asyncExpense = ref.watch(expenseDetailProvider(claimId));

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: asyncExpense.when(
            loading: () => const Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ComposerBackButton(),
                  SizedBox(height: AppSpacing.md),
                  Expanded(child: ListSkeleton()),
                ],
              ),
            ),
            error: (error, _) => Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ComposerBackButton(),
                  Expanded(
                    child: ErrorState(
                      message: describeError(error, isArabic),
                      retryLabel: AppStrings.retry(isArabic),
                      onRetry: () =>
                          ref.invalidate(expenseDetailProvider(claimId)),
                    ),
                  ),
                ],
              ),
            ),
            data: (expense) => Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(expenseDetailProvider(claimId));
                      await ref.read(expenseDetailProvider(claimId).future);
                    },
                    child: _Body(expense: expense, isArabic: isArabic),
                  ),
                ),
                _ActionBar(expense: expense, isArabic: isArabic),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.expense, required this.isArabic});

  final Expense expense;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final locale = isArabic ? 'ar' : 'en';
    final statusColor = expenseStatusColor(expense.status, colors);

    Widget info(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: colors.textTertiary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '$label: ',
                style: TextStyle(color: colors.textSecondary),
              ),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: AppSpacing.screenPadding,
      children: [
        const ComposerBackButton(),
        const SizedBox(height: AppSpacing.md),
        GlassSurface(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      expense.claimNumber ?? ExpenseStrings.detailTitle(isArabic),
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  StatusBadge(
                    label: expense.status.label(isArabic),
                    color: statusColor,
                  ),
                ],
              ),
              if (expense.purpose != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  expense.purpose!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                Formatters.currency(expense.amount, locale: locale),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brandPrimary,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (expense.employeeName != null)
                info(
                  Icons.badge_outlined,
                  ExpenseStrings.employee(isArabic),
                  expense.employeeName!,
                ),
              info(
                Icons.event_outlined,
                AppStrings.expenseDate(isArabic),
                Formatters.date(expense.date, locale: locale),
              ),
              if (expense.createdByName != null)
                info(
                  Icons.edit_note_rounded,
                  ExpenseStrings.filedBy(isArabic),
                  expense.createdByName!,
                ),
              if (expense.decidedByName != null)
                info(
                  Icons.verified_outlined,
                  ExpenseStrings.decidedBy(isArabic),
                  expense.decidedAt == null
                      ? expense.decidedByName!
                      : '${expense.decidedByName!} · '
                          '${Formatters.date(expense.decidedAt!, locale: locale)}',
                ),
              if (expense.rejectionReason != null)
                info(
                  Icons.info_outline_rounded,
                  ExpenseStrings.rejectionReason(isArabic),
                  expense.rejectionReason!,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader(
          title: ExpenseStrings.stepLines(isArabic),
          subtitle: ExpenseStrings.linesCount(isArabic, expense.lines.length),
        ),
        for (var i = 0; i < expense.lines.length; i++)
          _LineRow(
            index: i + 1,
            line: expense.lines[i],
            isArabic: isArabic,
            locale: locale,
          ),
        if (expense.lines.length > 1) ...[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: ExpenseStrings.byCategory(isArabic)),
          GlassSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                for (final (line, amount) in expense.totalsByCategory)
                  _CategoryBar(
                    line: line,
                    amount: amount,
                    share: expense.amount <= 0 ? 0 : amount / expense.amount,
                    isArabic: isArabic,
                    locale: locale,
                  ),
                const Divider(),
                ComposerSummaryRow(
                  label: ExpenseStrings.total(isArabic),
                  value: Formatters.currency(expense.amount, locale: locale),
                  bold: true,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.index,
    required this.line,
    required this.isArabic,
    required this.locale,
  });

  final int index;
  final ExpenseLine line;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final category = line.category;
    final color = category?.color ?? colors.kpiExpense;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              category?.icon ?? Icons.receipt_long_outlined,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$index. ${line.description}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${line.categoryLabel(isArabic)} · '
                  '${Formatters.date(line.date, locale: locale)}',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            Formatters.currency(line.amount, locale: locale),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.line,
    required this.amount,
    required this.share,
    required this.isArabic,
    required this.locale,
  });

  final ExpenseLine line;
  final double amount;
  final double share;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = line.category?.color ?? colors.kpiExpense;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(line.categoryLabel(isArabic))),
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
              value: share.clamp(0, 1).toDouble(),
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

/// Approve / reject / pay out, each shown only when the policy allows it on
/// this claim in its current state — and never on one's own claim.
class _ActionBar extends ConsumerWidget {
  const _ActionBar({required this.expense, required this.isArabic});

  final Expense expense;
  final bool isArabic;

  AccessDecision _can(AccessPolicy policy, ErpAction action) => policy.can(
        AccessRequest(
          ErpEntity.expenseClaim,
          action,
          state: expense.status.documentState,
          createdByUserId: expense.createdById?.toString(),
          submittedByUserId: expense.createdById?.toString(),
          amount: expense.amount,
        ),
      );

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    ExpenseDecision decision,
  ) async {
    final id = expense.recordId;
    if (id == null) return;
    final locale = isArabic ? 'ar' : 'en';
    final amount = Formatters.currency(expense.amount, locale: locale);
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.appColors;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _DecisionDialog(
        isArabic: isArabic,
        title: switch (decision) {
          ExpenseDecision.approve => ExpenseStrings.approve(isArabic),
          ExpenseDecision.reject => ExpenseStrings.rejectTitle(isArabic),
          ExpenseDecision.reimburse => ExpenseStrings.reimburse(isArabic),
        },
        message: switch (decision) {
          ExpenseDecision.approve =>
            ExpenseStrings.confirmApprove(isArabic, amount),
          ExpenseDecision.reject => null,
          ExpenseDecision.reimburse =>
            ExpenseStrings.confirmReimburse(isArabic, amount),
        },
        needsReason: decision == ExpenseDecision.reject,
      ),
    );
    if (reason == null) return;

    final ok = await ref.read(expenseActionControllerProvider.notifier).decide(
          id,
          decision,
          reason: reason.isEmpty ? null : reason,
        );
    if (ok) {
      messenger.showSnackBar(
        composerSnack(
          switch (decision) {
            ExpenseDecision.approve => ExpenseStrings.approved(isArabic),
            ExpenseDecision.reject => ExpenseStrings.rejected(isArabic),
            ExpenseDecision.reimburse => ExpenseStrings.reimbursed(isArabic),
          },
          colors.success,
        ),
      );
      return;
    }
    final error = ref.read(expenseActionControllerProvider).error;
    messenger.showSnackBar(
      composerSnack(
        error == null
            ? AppStrings.errorTitle(isArabic)
            : describeError(error, isArabic),
        colors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final policy = ref.watch(accessPolicyProvider);
    final busy = ref.watch(expenseActionControllerProvider).isLoading;
    final user = policy.user;

    // A claim for oneself is never decided by oneself, whoever typed it in.
    final ownClaim = user != null &&
        ((user.access.employeeId != null &&
                user.access.employeeId == expense.employeeId) ||
            (expense.createdById != null &&
                user.id == expense.createdById.toString()));

    final canApprove = !ownClaim && _can(policy, ErpAction.approve).isPermitted;
    final canReject = !ownClaim && _can(policy, ErpAction.reject).isPermitted;
    final canPay = !ownClaim && _can(policy, ErpAction.post).isPermitted;

    if (!canApprove && !canReject && !canPay) {
      final decidable = expense.status.documentState.allowedActions.any(
        (a) => a.isDecision || a == ErpAction.post,
      );
      if (ownClaim && decidable) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            ExpenseStrings.ownClaimNote(isArabic),
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textSecondary),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          if (canReject)
            Expanded(
              child: CustomPrimaryButton(
                label: ExpenseStrings.reject(isArabic),
                icon: Icons.close_rounded,
                variant: ButtonVariant.danger,
                isLoading: busy,
                onPressed: busy
                    ? null
                    : () => _run(context, ref, ExpenseDecision.reject),
              ),
            ),
          if (canReject && (canApprove || canPay))
            const SizedBox(width: AppSpacing.sm),
          if (canApprove)
            Expanded(
              child: CustomPrimaryButton(
                label: ExpenseStrings.approve(isArabic),
                icon: Icons.check_rounded,
                useGradient: true,
                isLoading: busy,
                onPressed: busy
                    ? null
                    : () => _run(context, ref, ExpenseDecision.approve),
              ),
            ),
          if (canPay)
            Expanded(
              child: CustomPrimaryButton(
                label: ExpenseStrings.reimburse(isArabic),
                icon: Icons.payments_rounded,
                useGradient: true,
                isLoading: busy,
                onPressed: busy
                    ? null
                    : () => _run(context, ref, ExpenseDecision.reimburse),
              ),
            ),
        ],
      ),
    );
  }
}

/// Confirms a decision; pops with the reason ('' when none is asked), or
/// null when cancelled.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({
    required this.isArabic,
    required this.title,
    required this.needsReason,
    this.message,
  });

  final bool isArabic;
  final String title;
  final String? message;
  final bool needsReason;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _ok => !widget.needsReason || _reason.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.message != null) Text(widget.message!),
          if (widget.needsReason)
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: ExpenseStrings.reasonLabel(isArabic),
                helperText: ExpenseStrings.reasonRequired(isArabic),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(ExpenseStrings.cancel(isArabic)),
        ),
        FilledButton(
          onPressed: _ok
              ? () => Navigator.of(context)
                  .pop(widget.needsReason ? _reason.text.trim() : '')
              : null,
          child: Text(ExpenseStrings.confirm(isArabic)),
        ),
      ],
    );
  }
}
