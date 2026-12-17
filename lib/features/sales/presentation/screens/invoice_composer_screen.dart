import 'dart:async';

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
import 'package:saudiaaaa/core/utils/number_input.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/invoice_composer_controller.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';
import 'package:saudiaaaa/features/sales/presentation/screens/invoice_detail_screen.dart';

/// The Invoice Composer (p.12) — the real create form behind every
/// "New invoice" button. `Action = CREATE + Entity = sales-invoices`.
///
/// Steps: identity → items → links → review → **save as draft**. Submitting
/// for approval is optional here; approving and posting happen on the
/// invoice itself, by someone else (segregation of duties).
///
/// Pass [invoiceId] to edit an existing draft (`EDIT`).
class InvoiceComposerScreen extends ConsumerStatefulWidget {
  const InvoiceComposerScreen({super.key, this.invoiceId});

  final int? invoiceId;

  @override
  ConsumerState<InvoiceComposerScreen> createState() =>
      _InvoiceComposerScreenState();
}

class _InvoiceComposerScreenState extends ConsumerState<InvoiceComposerScreen> {
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();
  final _dateController = TextEditingController();
  final _dueDateController = TextEditingController();
  final _customerController = TextEditingController();

  ProviderSubscription<AsyncValue<InvoiceDetail>>? _detailSubscription;
  bool _seeded = false;

  int? get _id => widget.invoiceId;

  @override
  void initState() {
    super.initState();
    final id = _id;
    if (id == null) {
      _seeded = true;
      return;
    }
    // Edit mode: seed the composer once the draft loads. The callback can
    // fire during this build, where providers may not be written — defer it.
    _detailSubscription = ref.listenManual<AsyncValue<InvoiceDetail>>(
      invoiceDetailProvider(id),
      (_, next) {
        final detail = next.valueOrNull;
        if (detail == null || _seeded) return;
        _seeded = true;
        scheduleMicrotask(() {
          if (!mounted) return;
          ref.read(invoiceComposerProvider(id).notifier).loadFrom(detail);
          _notesController.text = detail.notes ?? '';
          setState(() {});
        });
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _detailSubscription?.close();
    _referenceController.dispose();
    _notesController.dispose();
    _dateController.dispose();
    _dueDateController.dispose();
    _customerController.dispose();
    super.dispose();
  }

  // --- access ---------------------------------------------------------------

  AccessDecision _entryDecision(AccessPolicy policy) {
    final id = _id;
    if (id == null) {
      return policy.can(
        const AccessRequest(ErpEntity.salesInvoice, ErpAction.create),
      );
    }
    final detail = ref.read(invoiceDetailProvider(id)).valueOrNull;
    return policy.can(
      AccessRequest(
        ErpEntity.salesInvoice,
        ErpAction.edit,
        state: detail?.documentState,
        branchId: detail?.branchId,
      ),
    );
  }

  // --- actions --------------------------------------------------------------

  Future<void> _pickDate({required bool due}) async {
    final draft = ref.read(invoiceComposerProvider(_id)).draft;
    final initial = due ? draft.dueDate : draft.date;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year - 2),
      lastDate: DateTime(initial.year + 3),
    );
    if (picked == null) return;
    final controller = ref.read(invoiceComposerProvider(_id).notifier);
    if (due) {
      controller.setDueDate(picked);
    } else {
      controller.setDate(picked);
    }
  }

  Future<void> _pickCustomer(List<CustomerOption> customers, bool isArabic) async {
    final picked = await showModalBottomSheet<CustomerOption>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SearchPicker<CustomerOption>(
        title: isArabic ? 'اختيار العميل' : 'Choose customer',
        searchLabel: AppStrings.search(isArabic),
        items: customers,
        labelOf: (c) => c.name,
        subtitleOf: (c) => c.vatNumber == null
            ? null
            : '${isArabic ? 'الرقم الضريبي: ' : 'VAT no.: '}${c.vatNumber}',
      ),
    );
    if (picked != null) {
      ref.read(invoiceComposerProvider(_id).notifier).setCustomer(picked);
    }
  }

  Future<void> _editLine({
    required bool isArabic,
    required List<Product> products,
    int? index,
  }) async {
    final draft = ref.read(invoiceComposerProvider(_id)).draft;
    final existing = index == null ? null : draft.lines[index];
    final result = await showModalBottomSheet<InvoiceDraftLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LineEditor(
        isArabic: isArabic,
        products: products,
        initial: existing,
      ),
    );
    if (result == null) return;
    final controller = ref.read(invoiceComposerProvider(_id).notifier);
    if (index == null) {
      controller.addLine(result);
    } else {
      controller.replaceLine(index, result);
    }
  }

  Future<void> _save({required bool submit, required bool isArabic}) async {
    final state = ref.read(invoiceComposerProvider(_id));
    final problem = state.draft.problem;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;

    if (problem != null) {
      messenger.showSnackBar(_snack(problem.message(isArabic), colors.warning));
      return;
    }

    final result = await ref
        .read(invoiceComposerProvider(_id).notifier)
        .save(submit: submit);
    if (!mounted) return;

    if (result == null) {
      final error = ref.read(invoiceComposerProvider(_id)).error;
      messenger.showSnackBar(
        _snack(
          error == null
              ? AppStrings.errorTitle(isArabic)
              : describeError(error, isArabic),
          colors.error,
        ),
      );
      return;
    }

    messenger.showSnackBar(
      _snack(
        result.submitted
            ? (isArabic
                ? 'تم حفظ الفاتورة وتقديمها للاعتماد.'
                : 'Invoice saved and submitted for approval.')
            : (isArabic ? 'تم حفظ الفاتورة كمسودة.' : 'Invoice saved as draft.'),
        colors.success,
      ),
    );

    // Land on the real document the server now holds.
    if (_id == null) {
      unawaited(
        navigator.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => InvoiceDetailScreen(
              invoiceId: result.invoiceId,
              invoiceNumber: '#${result.invoiceId}',
            ),
          ),
        ),
      );
    } else {
      navigator.pop();
    }
  }

  SnackBar _snack(String message, Color color) => SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        ),
      );

  // --- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final policy = ref.watch(accessPolicyProvider);
    final colors = context.appColors;
    final id = _id;
    // Watched before any early return so the composer (and the draft seeded
    // into it in edit mode) stays alive while the invoice loads.
    final state = ref.watch(invoiceComposerProvider(id));

    if (id != null) {
      // Keep the detail alive (and re-evaluate access when it loads).
      final asyncDetail = ref.watch(invoiceDetailProvider(id));
      if (asyncDetail.isLoading && !_seeded) {
        return _frame(
          context,
          isArabic,
          const Center(child: CircularProgressIndicator()),
        );
      }
      if (asyncDetail.hasError) {
        return _frame(
          context,
          isArabic,
          ErrorState(
            message: describeError(asyncDetail.error!, isArabic),
            retryLabel: AppStrings.retry(isArabic),
            onRetry: () => ref.invalidate(invoiceDetailProvider(id)),
          ),
        );
      }
    }

    final decision = _entryDecision(policy);
    if (!decision.isPermitted) {
      return _frame(
        context,
        isArabic,
        EmptyState(
          title: isArabic ? 'غير مسموح' : 'Not allowed',
          subtitle: decision.reason(isArabic) ??
              (isArabic
                  ? 'لا تملك صلاحية إنشاء فاتورة.'
                  : 'You are not allowed to create invoices.'),
          icon: Icons.lock_outline_rounded,
        ),
      );
    }

    final asyncCustomers = ref.watch(invoiceCustomersProvider);
    final asyncProducts = ref.watch(invoiceProductsProvider);
    final canSubmit = policy.allows(ErpEntity.salesInvoice, ErpAction.submit);
    final locale = isArabic ? 'ar' : 'en';

    return PopScope(
      canPop: !state.isSaving,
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
                            _backButton(context, enabled: !state.isSaving),
                            const SizedBox(height: AppSpacing.md),
                            ScreenHeader(
                              title: state.isEditing
                                  ? (isArabic ? 'تعديل فاتورة' : 'Edit invoice')
                                  : AppStrings.newInvoice(isArabic),
                              subtitle: isArabic
                                  ? 'تُحفظ كمسودة؛ الاعتماد والترحيل خطوتان منفصلتان.'
                                  : 'Saved as a draft; approval and posting '
                                      'are separate steps.',
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            _identityStep(
                              context,
                              isArabic: isArabic,
                              locale: locale,
                              state: state,
                              asyncCustomers: asyncCustomers,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _itemsStep(
                              context,
                              isArabic: isArabic,
                              locale: locale,
                              state: state,
                              asyncProducts: asyncProducts,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _linksStep(isArabic: isArabic, state: state),
                            const SizedBox(height: AppSpacing.md),
                            _reviewStep(
                              context,
                              isArabic: isArabic,
                              locale: locale,
                              draft: state.draft,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _SaveBar(
                  colors: colors,
                  isArabic: isArabic,
                  isSaving: state.isSaving,
                  canSubmit: canSubmit,
                  onSaveDraft: () => _save(submit: false, isArabic: isArabic),
                  onSaveAndSubmit: () =>
                      _save(submit: true, isArabic: isArabic),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _frame(BuildContext context, bool isArabic, Widget body) => Scaffold(
        body: PremiumBackground(
          child: SafeArea(
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _backButton(context, enabled: true),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _backButton(BuildContext context, {required bool enabled}) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: enabled ? () => Navigator.of(context).pop() : null,
          style: IconButton.styleFrom(
            backgroundColor: context.appColors.inputFill,
          ),
        ),
      );

  // Step 1 — identity: customer, dates, terms.
  Widget _identityStep(
    BuildContext context, {
    required bool isArabic,
    required String locale,
    required InvoiceComposerState state,
    required AsyncValue<List<CustomerOption>> asyncCustomers,
  }) {
    final draft = state.draft;
    _dateController.text = Formatters.date(draft.date, locale: locale);
    _dueDateController.text = Formatters.date(draft.dueDate, locale: locale);

    final Widget customerField = asyncCustomers.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => ErrorState(
        message: describeError(error, isArabic),
        retryLabel: AppStrings.retry(isArabic),
        onRetry: () => ref.invalidate(invoiceCustomersProvider),
      ),
      data: (customers) {
        CustomerOption? selected;
        for (final c in customers) {
          if (c.id == draft.customerId) selected = c;
        }
        if (customers.isEmpty) {
          return Text(
            isArabic
                ? 'لا يوجد عملاء. أضف عميلًا من لوحة الإدارة أولًا.'
                : 'No customers yet. Add one in the back office first.',
            style: TextStyle(color: context.appColors.textSecondary),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextField(
              label: AppStrings.customers(isArabic),
              readOnly: true,
              prefixIcon: Icons.person_outline_rounded,
              controller: _customerController..text = selected?.name ?? '',
              suffixIcon: const Icon(Icons.expand_more_rounded),
              onTap: state.isSaving
                  ? null
                  : () => _pickCustomer(customers, isArabic),
            ),
            if (selected != null && selected.isOverCreditLimit) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'تنبيه: رصيد العميل تجاوز حد الائتمان.'
                    : 'Warning: this customer is over their credit limit.',
                style: TextStyle(color: context.appColors.warning),
              ),
            ],
          ],
        );
      },
    );

    return _StepCard(
      number: 1,
      title: isArabic ? 'الهوية' : 'Identity',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          customerField,
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: CustomTextField(
                  label: AppStrings.issueDate(isArabic),
                  readOnly: true,
                  controller: _dateController,
                  prefixIcon: Icons.event_outlined,
                  onTap: state.isSaving ? null : () => _pickDate(due: false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: CustomTextField(
                  label: AppStrings.dueDate(isArabic),
                  readOnly: true,
                  controller: _dueDateController,
                  prefixIcon: Icons.event_available_outlined,
                  onTap: state.isSaving ? null : () => _pickDate(due: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isArabic
                ? 'شروط الدفع: ${draft.paymentTermsDays} يوم'
                : 'Payment terms: ${draft.paymentTermsDays} days',
            style: TextStyle(color: context.appColors.textSecondary),
          ),
        ],
      ),
    );
  }

  // Step 2 — items.
  Widget _itemsStep(
    BuildContext context, {
    required bool isArabic,
    required String locale,
    required InvoiceComposerState state,
    required AsyncValue<List<Product>> asyncProducts,
  }) {
    final colors = context.appColors;
    final products = asyncProducts.valueOrNull ?? const <Product>[];
    final lines = state.draft.lines;

    return _StepCard(
      number: 2,
      title: AppStrings.invoiceItemsSection(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                isArabic ? 'لا توجد بنود بعد.' : 'No items yet.',
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
          for (var i = 0; i < lines.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                lines[i].description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${_qty(lines[i].quantity)} × '
                '${Formatters.currency(lines[i].unitPrice, locale: locale)}'
                '${lines[i].discount > 0 ? ' − ${Formatters.currency(lines[i].discount, locale: locale)}' : ''}'
                ' · ${lines[i].vat.label(isArabic)}',
                style: TextStyle(color: colors.textSecondary),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.currency(lines[i].totalPreview, locale: locale),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  IconButton(
                    tooltip: isArabic ? 'حذف البند' : 'Remove item',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: state.isSaving
                        ? null
                        : () => ref
                            .read(invoiceComposerProvider(_id).notifier)
                            .removeLine(i),
                  ),
                ],
              ),
              onTap: state.isSaving
                  ? null
                  : () => _editLine(
                        isArabic: isArabic,
                        products: products,
                        index: i,
                      ),
            ),
          const SizedBox(height: AppSpacing.sm),
          CustomPrimaryButton(
            label: isArabic ? 'إضافة بند' : 'Add item',
            icon: Icons.add_rounded,
            variant: ButtonVariant.secondary,
            onPressed: state.isSaving
                ? null
                : () => _editLine(isArabic: isArabic, products: products),
          ),
          if (asyncProducts.hasError) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'تعذر تحميل الأصناف؛ يمكنك إدخال البند يدويًا.'
                  : 'Products could not be loaded; you can still type an item.',
              style: TextStyle(color: colors.warning),
            ),
          ],
        ],
      ),
    );
  }

  // Step 3 — links: reference and notes.
  Widget _linksStep({
    required bool isArabic,
    required InvoiceComposerState state,
  }) {
    final notifier = ref.read(invoiceComposerProvider(_id).notifier);
    return _StepCard(
      number: 3,
      title: isArabic ? 'الربط والملاحظات' : 'Links & notes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextField(
            controller: _referenceController,
            label: isArabic
                ? 'المرجع (مشروع / أمر شراء / عقد)'
                : 'Reference (project / PO / contract)',
            prefixIcon: Icons.link_rounded,
            onChanged: notifier.setReference,
            readOnly: state.isSaving,
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            controller: _notesController,
            label: AppStrings.notes(isArabic),
            prefixIcon: Icons.notes_outlined,
            maxLines: 3,
            onChanged: notifier.setNotes,
            readOnly: state.isSaving,
          ),
        ],
      ),
    );
  }

  // Step 4 — review: preview totals. The server's figures are final.
  Widget _reviewStep(
    BuildContext context, {
    required bool isArabic,
    required String locale,
    required InvoiceDraft draft,
  }) {
    final colors = context.appColors;
    Widget row(String label, double value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: bold ? colors.textPrimary : colors.textSecondary,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                Formatters.currency(value, locale: locale),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        );

    return _StepCard(
      number: 4,
      title: isArabic ? 'المراجعة' : 'Review',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(AppStrings.subtotal(isArabic), draft.subtotalPreview),
          if (draft.discountPreview > 0)
            row(AppStrings.discount(isArabic), -draft.discountPreview),
          row(AppStrings.vat(isArabic), draft.vatPreview),
          const Divider(),
          row(AppStrings.total(isArabic), draft.totalPreview, bold: true),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isArabic
                ? 'أرقام تقديرية؛ الخادم يحسب الضريبة والإجمالي النهائي عند الحفظ.'
                : 'Estimate only — the server calculates the final tax and '
                    'total when you save.',
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  static String _qty(double q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toString();
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.child,
  });

  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: AppColors.brandPrimary,
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.colors,
    required this.isArabic,
    required this.isSaving,
    required this.canSubmit,
    required this.onSaveDraft,
    required this.onSaveAndSubmit,
  });

  final AppColorExtension colors;
  final bool isArabic;
  final bool isSaving;
  final bool canSubmit;
  final VoidCallback onSaveDraft;
  final VoidCallback onSaveAndSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: CustomPrimaryButton(
              label: isArabic ? 'حفظ كمسودة' : 'Save draft',
              icon: Icons.save_outlined,
              variant: ButtonVariant.secondary,
              isLoading: isSaving,
              onPressed: isSaving ? null : onSaveDraft,
            ),
          ),
          if (canSubmit) ...[
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: CustomPrimaryButton(
                label: isArabic ? 'حفظ وتقديم' : 'Save & submit',
                icon: Icons.send_rounded,
                useGradient: true,
                isLoading: isSaving,
                onPressed: isSaving ? null : onSaveAndSubmit,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet for one invoice line.
class _LineEditor extends StatefulWidget {
  const _LineEditor({
    required this.isArabic,
    required this.products,
    this.initial,
  });

  final bool isArabic;
  final List<Product> products;
  final InvoiceDraftLine? initial;

  @override
  State<_LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<_LineEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _description;
  late final TextEditingController _quantity;
  late final TextEditingController _price;
  late final TextEditingController _discount;
  int? _productId;
  late LineVat _vat;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _productId = initial?.productId;
    _vat = initial?.vat ?? LineVat.standard;
    _description = TextEditingController(text: initial?.description ?? '');
    _quantity = TextEditingController(
      text: initial == null ? '1' : _trim(initial.quantity),
    );
    _price = TextEditingController(
      text: initial == null ? '' : _trim(initial.unitPrice),
    );
    _discount = TextEditingController(
      text: initial == null || initial.discount == 0
          ? ''
          : _trim(initial.discount),
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    _description.dispose();
    _quantity.dispose();
    _price.dispose();
    _discount.dispose();
    super.dispose();
  }

  void _onProduct(int? id) {
    setState(() => _productId = id);
    if (id == null) return;
    for (final p in widget.products) {
      if (int.tryParse(p.id) == id) {
        _description.text = widget.isArabic ? p.nameAr : p.name;
        _price.text = _trim(p.unitPrice);
      }
    }
  }

  void _done() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final line = InvoiceDraftLine(
      productId: _productId,
      description: _description.text.trim(),
      quantity: parseAmountInput(_quantity.text) ?? 0,
      unitPrice: parseAmountInput(_price.text) ?? 0,
      discount: parseAmountInput(_discount.text) ?? 0,
      vat: _vat,
    );
    if (!line.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            InvoiceDraftProblem.invalidLine.message(widget.isArabic),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(line);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final productItems = <DropdownMenuItem<int?>>[
      DropdownMenuItem<int?>(
        value: null,
        child: Text(isArabic ? 'بند حر (بدون صنف)' : 'Free-text item'),
      ),
      for (final p in widget.products)
        if (int.tryParse(p.id) != null)
          DropdownMenuItem<int?>(
            value: int.parse(p.id),
            child: Text(
              '${isArabic ? p.nameAr : p.name} · ${p.sku}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
    ];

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
                    ? (isArabic ? 'إضافة بند' : 'Add item')
                    : (isArabic ? 'تعديل البند' : 'Edit item'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int?>(
                // A product that isn't in the loaded list (still loading,
                // inactive, failed) must not crash the dropdown.
                initialValue: productItems.any((i) => i.value == _productId)
                    ? _productId
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: isArabic ? 'الصنف' : 'Product',
                  prefixIcon: const Icon(Icons.inventory_2_outlined, size: 20),
                ),
                items: productItems,
                onChanged: _onProduct,
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _description,
                label: AppStrings.description(isArabic),
                prefixIcon: Icons.short_text_rounded,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? (isArabic ? 'الوصف مطلوب' : 'Description is required')
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _quantity,
                      label: isArabic ? 'الكمية' : 'Quantity',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        final q = parseAmountInput(v);
                        return (q == null || q <= 0)
                            ? (isArabic ? 'كمية غير صحيحة' : 'Invalid quantity')
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CustomTextField(
                      controller: _price,
                      label: isArabic ? 'سعر الوحدة' : 'Unit price',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) => parseAmountInput(v) == null
                          ? (isArabic ? 'سعر غير صحيح' : 'Invalid price')
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _discount,
                      label: AppStrings.discount(isArabic),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        return parseAmountInput(v) == null
                            ? (isArabic ? 'خصم غير صحيح' : 'Invalid discount')
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DropdownButtonFormField<LineVat>(
                      initialValue: _vat,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: AppStrings.vat(isArabic),
                      ),
                      items: [
                        for (final v in LineVat.values)
                          DropdownMenuItem<LineVat>(
                            value: v,
                            child: Text(
                              v.label(isArabic),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _vat = v ?? LineVat.standard),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              CustomPrimaryButton(
                label: isArabic ? 'تم' : 'Done',
                icon: Icons.check_rounded,
                useGradient: true,
                onPressed: _done,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A searchable list in a bottom sheet.
class _SearchPicker<T> extends StatefulWidget {
  const _SearchPicker({
    required this.title,
    required this.searchLabel,
    required this.items,
    required this.labelOf,
    this.subtitleOf,
  });

  final String title;
  final String searchLabel;
  final List<T> items;
  final String Function(T) labelOf;
  final String? Function(T)? subtitleOf;

  @override
  State<_SearchPicker<T>> createState() => _SearchPickerState<T>();
}

class _SearchPickerState<T> extends State<_SearchPicker<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items
            .where((i) => widget.labelOf(i).toLowerCase().contains(q))
            .toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            CustomTextField(
              label: widget.searchLabel,
              prefixIcon: Icons.search_rounded,
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  final subtitle = widget.subtitleOf?.call(item);
                  return ListTile(
                    title: Text(widget.labelOf(item)),
                    subtitle: subtitle == null ? null : Text(subtitle),
                    onTap: () => Navigator.of(context).pop(item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
