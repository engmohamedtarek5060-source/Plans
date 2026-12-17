import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/utils/number_input.dart';
import 'package:saudiaaaa/core/utils/validators.dart';
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/employee_option.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_draft.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/new_expense.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/add_expense_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/expense_strings.dart';

/// The expense claim composer — `Action = CREATE + Entity = expense-claims`.
///
/// Steps: claim (employee, date, purpose) → lines (بنود: each with its own
/// category, description, date and amount) → summary per category. Files
/// one claim with every line against `POST /hr/expense-claims`; the claim
/// lands `PENDING`, for someone else to approve and pay out.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _purposeController = TextEditingController();
  final _dateController = TextEditingController();
  final _employeeController = TextEditingController();

  ExpenseDraft _draft = ExpenseDraft.start();

  @override
  void dispose() {
    _purposeController.dispose();
    _dateController.dispose();
    _employeeController.dispose();
    super.dispose();
  }

  void _update(ExpenseDraft draft) => setState(() => _draft = draft);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.date,
      // Expenses are historical: a generous back-window, no future claims.
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) _update(_draft.copyWith(date: picked));
  }

  Future<void> _pickEmployee(
    List<EmployeeOption> employees,
    bool isArabic,
  ) async {
    final picked = await showSearchPicker<EmployeeOption>(
      context,
      title: AppStrings.employee(isArabic),
      searchLabel: AppStrings.search(isArabic),
      items: employees,
      labelOf: (e) => e.label(isArabic),
      matches: (e, q) =>
          e.name.toLowerCase().contains(q) || e.nameAr.contains(q),
    );
    if (picked != null) _update(_draft.copyWith(employeeId: picked.id));
  }

  Future<void> _editLine({
    required bool isArabic,
    ExpenseDraftLine? existing,
  }) async {
    final result = await showModalBottomSheet<_LineResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ExpenseLineEditor(
        isArabic: isArabic,
        initial: existing,
        defaultDate: _draft.date,
      ),
    );
    if (result == null || !mounted) return;
    _update(
      existing == null
          ? _draft.addLine(result.line)
          : _draft.replaceLine(existing.uid, result.line),
    );
    if (result.addAnother) await _editLine(isArabic: isArabic);
  }

  Future<bool> _confirmDiscard(bool isArabic) async {
    if (_draft.lines.isEmpty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ExpenseStrings.discardTitle(isArabic)),
        content: Text(ExpenseStrings.discardBody(isArabic)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(ExpenseStrings.keepEditing(isArabic)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(ExpenseStrings.discard(isArabic)),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _submit(bool isArabic) async {
    if (ref.read(addExpenseControllerProvider).isLoading) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;

    final problem = _draft.problem();
    if (problem != null) {
      messenger.showSnackBar(
        composerSnack(problem.message(isArabic), colors.warning),
      );
      return;
    }

    final succeeded = await ref
        .read(addExpenseControllerProvider.notifier)
        .submit(_draft.toNewExpense());
    if (!mounted) return;

    if (succeeded) {
      navigator.pop();
      messenger.showSnackBar(
        composerSnack(ExpenseStrings.submitted(isArabic), colors.success),
      );
      return;
    }

    final error = ref.read(addExpenseControllerProvider).error;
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
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final policy = ref.watch(accessPolicyProvider);
    final asyncEmployees = ref.watch(employeeOptionsProvider);
    final isSubmitting = ref.watch(addExpenseControllerProvider).isLoading;

    if (!policy.allows(ErpEntity.expenseClaim, ErpAction.create)) {
      return _frame(
        EmptyState(
          title: ExpenseStrings.notAllowed(isArabic),
          subtitle: ExpenseStrings.notAllowedBody(isArabic),
          icon: Icons.lock_outline_rounded,
        ),
      );
    }

    // Someone who can only claim for themselves gets themselves, preset.
    final employees = asyncEmployees.valueOrNull;
    if (_draft.employeeId == null &&
        employees != null &&
        employees.length == 1) {
      final only = employees.first.id;
      scheduleMicrotask(() {
        if (mounted && _draft.employeeId == null) {
          _update(_draft.copyWith(employeeId: only));
        }
      });
    }

    return PopScope(
      canPop: !isSubmitting && _draft.lines.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || isSubmitting) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard(isArabic)) navigator.pop();
      },
      child: Scaffold(
        body: PremiumBackground(
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: AppSpacing.screenPadding,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: IconButton(
                                icon: const Icon(Icons.arrow_back_rounded),
                                onPressed: isSubmitting
                                    ? null
                                    : () => Navigator.of(context).maybePop(),
                                style: IconButton.styleFrom(
                                  backgroundColor: context.appColors.inputFill,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ScreenHeader(
                              title: ExpenseStrings.composerTitle(isArabic),
                              subtitle:
                                  ExpenseStrings.composerSubtitle(isArabic),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            _claimStep(
                              isArabic: isArabic,
                              locale: locale,
                              asyncEmployees: asyncEmployees,
                              isSubmitting: isSubmitting,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _linesStep(
                              isArabic: isArabic,
                              locale: locale,
                              isSubmitting: isSubmitting,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _summaryStep(isArabic: isArabic, locale: locale),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: CustomPrimaryButton(
                      label: _draft.lines.isEmpty
                          ? ExpenseStrings.submit(isArabic)
                          : '${ExpenseStrings.submit(isArabic)} · '
                              '${Formatters.currency(_draft.total, locale: locale)}',
                      icon: Icons.send_rounded,
                      useGradient: true,
                      isLoading: isSubmitting,
                      onPressed: isSubmitting || _draft.lines.isEmpty
                          ? null
                          : () => _submit(isArabic),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _frame(Widget body) => Scaffold(
        body: PremiumBackground(
          child: SafeArea(
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ComposerBackButton(),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      );

  // Step 1 — who, when, what for.
  Widget _claimStep({
    required bool isArabic,
    required String locale,
    required AsyncValue<List<EmployeeOption>> asyncEmployees,
    required bool isSubmitting,
  }) {
    _dateController.text = Formatters.date(_draft.date, locale: locale);

    final Widget employeeField = asyncEmployees.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => ErrorState(
        message: describeError(error, isArabic),
        retryLabel: AppStrings.retry(isArabic),
        onRetry: () => ref.invalidate(employeeOptionsProvider),
      ),
      data: (employees) {
        if (employees.isEmpty) {
          return EmptyState(
            title: AppStrings.noEmployeesTitle(isArabic),
            subtitle: AppStrings.noEmployeesSubtitle(isArabic),
            icon: Icons.badge_outlined,
          );
        }
        EmployeeOption? selected;
        for (final e in employees) {
          if (e.id == _draft.employeeId) selected = e;
        }
        _employeeController.text = selected?.label(isArabic) ?? '';
        return CustomTextField(
          label: AppStrings.employee(isArabic),
          readOnly: true,
          controller: _employeeController,
          prefixIcon: Icons.badge_outlined,
          suffixIcon: employees.length > 1
              ? const Icon(Icons.expand_more_rounded)
              : null,
          onTap: isSubmitting || employees.length <= 1
              ? null
              : () => _pickEmployee(employees, isArabic),
        );
      },
    );

    return ComposerStepCard(
      number: 1,
      title: ExpenseStrings.stepClaim(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          employeeField,
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            label: ExpenseStrings.claimDate(isArabic),
            readOnly: true,
            controller: _dateController,
            prefixIcon: Icons.event_outlined,
            onTap: isSubmitting ? null : _pickDate,
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            controller: _purposeController,
            label: ExpenseStrings.purpose(isArabic),
            prefixIcon: Icons.notes_outlined,
            readOnly: isSubmitting,
            onChanged: (v) => _update(_draft.copyWith(purpose: v)),
          ),
        ],
      ),
    );
  }

  // Step 2 — the lines (بنود).
  Widget _linesStep({
    required bool isArabic,
    required String locale,
    required bool isSubmitting,
  }) {
    final colors = context.appColors;
    return ComposerStepCard(
      number: 2,
      title: ExpenseStrings.stepLines(isArabic),
      trailing: _draft.lines.isEmpty
          ? null
          : Text(
              ExpenseStrings.linesCount(isArabic, _draft.lines.length),
              style: const TextStyle(
                color: AppColors.brandPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_draft.lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                ExpenseStrings.noLines(isArabic),
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
          for (var i = 0; i < _draft.lines.length; i++)
            _LineCard(
              index: i + 1,
              line: _draft.lines[i],
              isArabic: isArabic,
              locale: locale,
              enabled: !isSubmitting,
              onTap: () =>
                  _editLine(isArabic: isArabic, existing: _draft.lines[i]),
              onDuplicate: () =>
                  _update(_draft.duplicateLine(_draft.lines[i].uid)),
              onRemove: () => _update(_draft.removeLine(_draft.lines[i].uid)),
            ),
          const SizedBox(height: AppSpacing.sm),
          CustomPrimaryButton(
            label: ExpenseStrings.addLine(isArabic),
            icon: Icons.add_rounded,
            variant: ButtonVariant.secondary,
            onPressed:
                isSubmitting ? null : () => _editLine(isArabic: isArabic),
          ),
        ],
      ),
    );
  }

  // Step 3 — totals per category.
  Widget _summaryStep({required bool isArabic, required String locale}) {
    final colors = context.appColors;
    final byCategory = _draft.totalsByCategory;
    return ComposerStepCard(
      number: 3,
      title: ExpenseStrings.stepSummary(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (category, amount) in byCategory)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(category.icon, color: category.color, size: 18),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      category.label(isArabic),
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
                  Text(
                    Formatters.currency(amount, locale: locale),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          if (byCategory.isNotEmpty) const Divider(),
          ComposerSummaryRow(
            label: ExpenseStrings.total(isArabic),
            value: Formatters.currency(_draft.total, locale: locale),
            bold: true,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            ExpenseStrings.approvalNote(isArabic),
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.index,
    required this.line,
    required this.isArabic,
    required this.locale,
    required this.enabled,
    required this.onTap,
    required this.onDuplicate,
    required this.onRemove,
  });

  final int index;
  final ExpenseDraftLine line;
  final bool isArabic;
  final String locale;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onDuplicate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final category = line.category;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: colors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        border: Border.all(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.xxs,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: category.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(category.icon, color: category.color, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$index. ${line.description}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${category.label(isArabic)} · '
                      '${Formatters.date(line.date, locale: locale)}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                Formatters.currency(line.amount, locale: locale),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              PopupMenuButton<int>(
                enabled: enabled,
                icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
                onSelected: (value) {
                  switch (value) {
                    case 0:
                      onTap();
                    case 1:
                      onDuplicate();
                    default:
                      onRemove();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 0,
                    child: Text(ExpenseStrings.editLine(isArabic)),
                  ),
                  PopupMenuItem(
                    value: 1,
                    child: Text(ExpenseStrings.duplicateLine(isArabic)),
                  ),
                  PopupMenuItem(
                    value: 2,
                    child: Text(
                      ExpenseStrings.removeLine(isArabic),
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LineResult {
  const _LineResult(this.line, {this.addAnother = false});

  final ExpenseDraftLine line;
  final bool addAnother;
}

/// Bottom sheet for one line: category, description, date, amount.
class _ExpenseLineEditor extends StatefulWidget {
  const _ExpenseLineEditor({
    required this.isArabic,
    required this.defaultDate,
    this.initial,
  });

  final bool isArabic;
  final DateTime defaultDate;
  final ExpenseDraftLine? initial;

  @override
  State<_ExpenseLineEditor> createState() => _ExpenseLineEditorState();
}

class _ExpenseLineEditorState extends State<_ExpenseLineEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _description;
  late final TextEditingController _amount;
  final _dateController = TextEditingController();
  late ExpenseCategory _category;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _category = initial?.category ?? ExpenseCategory.travel;
    _date = initial?.date ?? widget.defaultDate;
    _description = TextEditingController(text: initial?.description ?? '');
    _amount = TextEditingController(
      text: initial == null ? '' : _trim(initial.amount),
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _done({bool addAnother = false}) {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = parseAmountInput(_amount.text);
    if (amount == null) return;
    Navigator.of(context).pop(
      _LineResult(
        ExpenseDraftLine(
          uid: widget.initial?.uid ?? 0,
          category: _category,
          description: _description.text.trim(),
          amount: amount,
          date: _date,
        ),
        addAnother: addAnother,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final colors = context.appColors;
    _dateController.text =
        Formatters.date(_date, locale: isArabic ? 'ar' : 'en');

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null
                    ? ExpenseStrings.addLine(isArabic)
                    : ExpenseStrings.editLine(isArabic),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                AppStrings.expenseCategory(isArabic),
                style: TextStyle(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final category in ExpenseCategory.values)
                    ChoiceChip(
                      avatar: Icon(
                        category.icon,
                        size: 18,
                        color: _category == category
                            ? Colors.white
                            : category.color,
                      ),
                      label: Text(category.label(isArabic)),
                      selected: _category == category,
                      selectedColor: category.color,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _category == category
                            ? Colors.white
                            : colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _category = category),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _description,
                label: ExpenseStrings.lineDescription(isArabic),
                prefixIcon: Icons.short_text_rounded,
                autofocus: widget.initial == null,
                validator: (value) => Validators.requiredText(
                  value,
                  message: AppStrings.descriptionRequired(isArabic),
                  minLength: NewExpense.minDescriptionLength,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _amount,
                      label: AppStrings.amount(isArabic),
                      prefixIcon: Icons.payments_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) => Validators.amount(
                        value,
                        message: AppStrings.amountRequired(isArabic),
                        min: NewExpense.minLineAmount,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CustomTextField(
                      label: ExpenseStrings.lineDate(isArabic),
                      readOnly: true,
                      controller: _dateController,
                      prefixIcon: Icons.event_outlined,
                      onTap: _pickDate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  if (widget.initial == null) ...[
                    Expanded(
                      child: CustomPrimaryButton(
                        label: ExpenseStrings.saveAndAddAnother(isArabic),
                        icon: Icons.playlist_add_rounded,
                        variant: ButtonVariant.secondary,
                        onPressed: () => _done(addAnother: true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: CustomPrimaryButton(
                      label: ExpenseStrings.done(isArabic),
                      icon: Icons.check_rounded,
                      useGradient: true,
                      onPressed: _done,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
