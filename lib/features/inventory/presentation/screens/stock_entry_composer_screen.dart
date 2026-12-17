import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/utils/number_input.dart';
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_entry_draft.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/stock_controllers.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';

/// The stock entry composer — "Add stock" / "Issue stock".
/// `Action = CREATE + Entity = stock-movements`.
///
/// Steps: direction and warehouse → items → reference and notes → review.
/// One entry holds many products; each is recorded as one movement in the
/// register, exactly as the website records them.
class StockEntryComposerScreen extends ConsumerStatefulWidget {
  const StockEntryComposerScreen({
    super.key,
    this.initialType = StockMovementType.stockIn,
    this.initialProduct,
  });

  final StockMovementType initialType;

  /// Opens the item editor on this product straight away (from a product's
  /// detail screen).
  final Product? initialProduct;

  @override
  ConsumerState<StockEntryComposerScreen> createState() =>
      _StockEntryComposerScreenState();
}

class _StockEntryComposerScreenState
    extends ConsumerState<StockEntryComposerScreen> {
  final _dateController = TextEditingController();
  final _warehouseController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  bool _warehouseSeeded = false;

  @override
  void initState() {
    super.initState();
    // Providers may not be written while the tree builds: seed after it.
    scheduleMicrotask(() {
      if (!mounted) return;
      ref
          .read(stockEntryControllerProvider.notifier)
          .start(type: widget.initialType);
      final product = widget.initialProduct;
      if (product != null) {
        final isArabic = ref.read(localeProvider.notifier).isArabic;
        unawaited(_editLine(isArabic: isArabic, preset: product));
      }
    });
  }

  @override
  void dispose() {
    _dateController.dispose();
    _warehouseController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  StockEntryController get _controller =>
      ref.read(stockEntryControllerProvider.notifier);

  /// On-hand quantity per product in the chosen warehouse, for the products
  /// whose detail has loaded. Feeds the "more than you hold" check.
  Map<int, int> _available(StockEntryDraft draft) {
    final warehouseId = draft.warehouseId;
    if (warehouseId == null) return const {};
    final result = <int, int>{};
    for (final line in draft.lines) {
      final product =
          ref.read(productDetailProvider(line.productId)).valueOrNull;
      final quantity = product?.quantityIn(warehouseId);
      if (quantity != null) result[line.productId] = quantity;
    }
    return result;
  }

  Future<void> _pickDate() async {
    final draft = ref.read(stockEntryControllerProvider).draft;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: draft.date,
      firstDate: DateTime(now.year - 2),
      // Stock cannot arrive tomorrow.
      lastDate: now,
    );
    if (picked != null) _controller.setDate(picked);
  }

  Future<void> _pickWarehouse(
    List<Warehouse> warehouses,
    bool isArabic,
  ) async {
    final picked = await showSearchPicker<Warehouse>(
      context,
      title: InventoryStrings.chooseWarehouse(isArabic),
      searchLabel: AppStrings.search(isArabic),
      items: warehouses,
      labelOf: (w) => w.label(isArabic),
      subtitleOf: (w) => [
        if (w.code.isNotEmpty) w.code,
        if (w.location != null) w.location!,
      ].join(' · '),
    );
    if (picked != null) _controller.setWarehouse(picked.id);
  }

  Future<void> _editLine({
    required bool isArabic,
    StockEntryLine? existing,
    Product? preset,
  }) async {
    final draft = ref.read(stockEntryControllerProvider).draft;
    final result = await showModalBottomSheet<_LineResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _StockLineEditor(
        isArabic: isArabic,
        type: draft.type,
        warehouseId: draft.warehouseId,
        initial: existing,
        preset: preset,
      ),
    );
    if (result == null || !mounted) return;
    if (existing == null) {
      _controller.addLine(result.line);
    } else {
      _controller.replaceLine(existing.uid, result.line);
    }
    if (result.addAnother) {
      await _editLine(isArabic: isArabic);
    }
  }

  Future<void> _save(bool isArabic) async {
    final state = ref.read(stockEntryControllerProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;
    final available = _available(state.draft);

    final problem = state.draft.problem(available: available);
    if (problem != null) {
      messenger.showSnackBar(
        composerSnack(problem.message(isArabic), colors.warning),
      );
      return;
    }

    final isIn = state.draft.type.isIn;
    final ok = await _controller.save(available: available);
    if (!mounted) return;

    final after = ref.read(stockEntryControllerProvider);
    if (ok) {
      navigator.pop();
      messenger.showSnackBar(
        composerSnack(
          InventoryStrings.saved(isArabic, after.savedLines, isIn: isIn),
          colors.success,
        ),
      );
      return;
    }

    final error = after.error;
    final message = error == null
        ? AppStrings.errorTitle(isArabic)
        : _describeStockError(error, isArabic);
    messenger.showSnackBar(
      composerSnack(
        after.savedLines > 0
            ? '$message\n${InventoryStrings.partiallySaved(isArabic, after.savedLines)}'
            : message,
        colors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final policy = ref.watch(accessPolicyProvider);
    final state = ref.watch(stockEntryControllerProvider);
    final draft = state.draft;
    final asyncWarehouses = ref.watch(warehousesProvider);

    // Default to the main store once the list arrives.
    final warehouses = asyncWarehouses.valueOrNull;
    if (!_warehouseSeeded && warehouses != null && warehouses.isNotEmpty) {
      _warehouseSeeded = true;
      if (draft.warehouseId == null) {
        scheduleMicrotask(() {
          if (mounted) _controller.setWarehouse(warehouses.first.id);
        });
      }
    }

    // Keep the chosen products' details alive: they carry the per-warehouse
    // quantities the issue check needs.
    for (final line in draft.lines) {
      ref.watch(productDetailProvider(line.productId));
    }

    if (!policy.allows(ErpEntity.stockMovement, ErpAction.create)) {
      return _frame(
        EmptyState(
          title: InventoryStrings.notAllowed(isArabic),
          subtitle: InventoryStrings.notAllowedStock(isArabic),
          icon: Icons.lock_outline_rounded,
        ),
      );
    }

    final available = _available(draft);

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
                            ComposerBackButton(enabled: !state.isSaving),
                            const SizedBox(height: AppSpacing.md),
                            ScreenHeader(
                              title: InventoryStrings.entryTitle(
                                isArabic,
                                isIn: draft.type.isIn,
                              ),
                              subtitle: InventoryStrings.entrySubtitle(isArabic),
                            ),
                            if (state.savedLines > 0) ...[
                              const SizedBox(height: AppSpacing.md),
                              _Banner(
                                text: InventoryStrings.partiallySaved(
                                  isArabic,
                                  state.savedLines,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            _movementStep(
                              isArabic: isArabic,
                              locale: locale,
                              state: state,
                              asyncWarehouses: asyncWarehouses,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _itemsStep(
                              isArabic: isArabic,
                              locale: locale,
                              state: state,
                              available: available,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _notesStep(isArabic: isArabic, state: state),
                            const SizedBox(height: AppSpacing.md),
                            _reviewStep(
                              isArabic: isArabic,
                              locale: locale,
                              draft: draft,
                            ),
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
                      label: draft.type.isIn
                          ? InventoryStrings.saveIn(isArabic)
                          : InventoryStrings.saveOut(isArabic),
                      icon: draft.type.isIn
                          ? Icons.move_to_inbox_rounded
                          : Icons.outbox_rounded,
                      useGradient: true,
                      isLoading: state.isSaving,
                      onPressed: state.isSaving || draft.lines.isEmpty
                          ? null
                          : () => _save(isArabic),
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

  // Step 1 — direction, warehouse, date.
  Widget _movementStep({
    required bool isArabic,
    required String locale,
    required StockEntryState state,
    required AsyncValue<List<Warehouse>> asyncWarehouses,
  }) {
    final colors = context.appColors;
    final draft = state.draft;
    _dateController.text = Formatters.date(draft.date, locale: locale);

    final Widget warehouseField = asyncWarehouses.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => ErrorState(
        message: describeError(error, isArabic),
        retryLabel: AppStrings.retry(isArabic),
        onRetry: () => ref.invalidate(warehousesProvider),
      ),
      data: (warehouses) {
        if (warehouses.isEmpty) {
          return Text(
            InventoryStrings.noWarehouses(isArabic),
            style: TextStyle(color: colors.warning),
          );
        }
        Warehouse? selected;
        for (final w in warehouses) {
          if (w.id == draft.warehouseId) selected = w;
        }
        _warehouseController.text = selected?.label(isArabic) ?? '';
        return CustomTextField(
          label: InventoryStrings.warehouse(isArabic),
          readOnly: true,
          controller: _warehouseController,
          prefixIcon: Icons.warehouse_outlined,
          suffixIcon: const Icon(Icons.expand_more_rounded),
          onTap: state.isSaving
              ? null
              : () => _pickWarehouse(warehouses, isArabic),
        );
      },
    );

    return ComposerStepCard(
      number: 1,
      title: InventoryStrings.stepMovement(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<StockMovementType>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: StockMovementType.stockIn,
                icon: const Icon(Icons.south_west_rounded),
                label: Text(StockMovementType.stockIn.label(isArabic)),
              ),
              ButtonSegment(
                value: StockMovementType.stockOut,
                icon: const Icon(Icons.north_east_rounded),
                label: Text(StockMovementType.stockOut.label(isArabic)),
              ),
            ],
            selected: {draft.type},
            onSelectionChanged: state.isSaving
                ? null
                : (selection) => _controller.setType(selection.first),
          ),
          const SizedBox(height: AppSpacing.md),
          warehouseField,
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            label: InventoryStrings.movementDate(isArabic),
            readOnly: true,
            controller: _dateController,
            prefixIcon: Icons.event_outlined,
            onTap: state.isSaving ? null : _pickDate,
          ),
        ],
      ),
    );
  }

  // Step 2 — the items.
  Widget _itemsStep({
    required bool isArabic,
    required String locale,
    required StockEntryState state,
    required Map<int, int> available,
  }) {
    final colors = context.appColors;
    final draft = state.draft;
    final isOut = !draft.type.isIn;

    return ComposerStepCard(
      number: 2,
      title: InventoryStrings.stepItems(isArabic),
      trailing: draft.lines.isEmpty
          ? null
          : Text(
              '${draft.lines.length}',
              style: const TextStyle(
                color: AppColors.brandPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (draft.lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                InventoryStrings.noItems(isArabic),
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
          for (final line in draft.lines)
            _LineTile(
              line: line,
              isArabic: isArabic,
              locale: locale,
              isOut: isOut,
              available: available[line.productId],
              failed: state.failedLineUid == line.uid,
              enabled: !state.isSaving,
              onTap: () => _editLine(isArabic: isArabic, existing: line),
              onRemove: () => _controller.removeLine(line.uid),
            ),
          const SizedBox(height: AppSpacing.sm),
          CustomPrimaryButton(
            label: InventoryStrings.addItem(isArabic),
            icon: Icons.add_rounded,
            variant: ButtonVariant.secondary,
            onPressed: state.isSaving || draft.warehouseId == null
                ? null
                : () => _editLine(isArabic: isArabic),
          ),
        ],
      ),
    );
  }

  // Step 3 — reference and notes.
  Widget _notesStep({required bool isArabic, required StockEntryState state}) {
    final isIn = state.draft.type.isIn;
    return ComposerStepCard(
      number: 3,
      title: InventoryStrings.stepNotes(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextField(
            controller: _referenceController,
            label: InventoryStrings.reference(isArabic, isIn: isIn),
            prefixIcon: Icons.tag_rounded,
            readOnly: state.isSaving,
            onChanged: _controller.setReference,
          ),
          const SizedBox(height: AppSpacing.md),
          CustomTextField(
            controller: _notesController,
            label: InventoryStrings.notes(isArabic),
            prefixIcon: Icons.notes_outlined,
            maxLines: 3,
            readOnly: state.isSaving,
            onChanged: _controller.setNotes,
          ),
        ],
      ),
    );
  }

  // Step 4 — review.
  Widget _reviewStep({
    required bool isArabic,
    required String locale,
    required StockEntryDraft draft,
  }) {
    final colors = context.appColors;
    return ComposerStepCard(
      number: 4,
      title: InventoryStrings.stepReview(isArabic),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ComposerSummaryRow(
            label: InventoryStrings.itemsCount(isArabic),
            value: '${draft.lines.length}',
          ),
          // Bags and tonnes do not add up: the total quantity is shown only
          // when every line counts in the same unit.
          if (draft.sharedUnit case final unit?)
            ComposerSummaryRow(
              label: InventoryStrings.totalQuantity(isArabic),
              value:
                  '${draft.totalQuantity} ${UnitOfMeasure.labelFor(unit, isArabic)}',
            ),
          const Divider(),
          ComposerSummaryRow(
            label: InventoryStrings.totalValue(isArabic),
            value: Formatters.currency(draft.totalValue, locale: locale),
            bold: true,
            valueColor: draft.type.isIn ? colors.success : colors.error,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            InventoryStrings.valueEstimate(isArabic),
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// A stock error in words: the server's "not enough stock" gets its own
/// sentence (its 409 would otherwise read as "already exists").
String _describeStockError(Object error, bool isArabic) {
  if (error is ApiException && error.code == 'INSUFFICIENT_STOCK') {
    final detail = error.message;
    return isArabic
        ? '${InventoryStrings.insufficientStock(true)} ($detail)'
        : detail;
  }
  return describeError(error, isArabic);
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: colors.warning, size: 20),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(text, style: TextStyle(color: colors.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.line,
    required this.isArabic,
    required this.locale,
    required this.isOut,
    required this.available,
    required this.failed,
    required this.enabled,
    required this.onTap,
    required this.onRemove,
  });

  final StockEntryLine line;
  final bool isArabic;
  final String locale;
  final bool isOut;
  final int? available;
  final bool failed;
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final unit = UnitOfMeasure.labelFor(line.unitOfMeasure, isArabic);
    final short = isOut && available != null && line.quantity > available!;
    final alert = failed || short;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: alert ? colors.error.withValues(alpha: 0.06) : colors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        border: Border.all(
          color: alert ? colors.error.withValues(alpha: 0.5) : colors.cardBorder,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.only(
          start: AppSpacing.sm,
          end: AppSpacing.xxs,
        ),
        onTap: enabled ? onTap : null,
        title: Text(
          line.label(isArabic),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${line.sku} · ${line.quantity} $unit × '
              '${Formatters.currency(line.unitCost, locale: locale)}',
              style: TextStyle(color: colors.textSecondary),
            ),
            if (isOut && available != null)
              Text(
                short
                    ? InventoryStrings.exceeds(isArabic)
                    : InventoryStrings.available(isArabic, '$available $unit'),
                style: TextStyle(
                  color: short ? colors.error : colors.textTertiary,
                  fontSize: 12,
                  fontWeight: short ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Formatters.currency(line.value, locale: locale),
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            IconButton(
              tooltip: InventoryStrings.removeItem(isArabic),
              icon: Icon(Icons.delete_outline_rounded, color: colors.error),
              onPressed: enabled ? onRemove : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _LineResult {
  const _LineResult(this.line, {this.addAnother = false});

  final StockEntryLine line;
  final bool addAnother;
}

/// Bottom sheet for one item of the entry.
class _StockLineEditor extends ConsumerStatefulWidget {
  const _StockLineEditor({
    required this.isArabic,
    required this.type,
    required this.warehouseId,
    this.initial,
    this.preset,
  });

  final bool isArabic;
  final StockMovementType type;
  final int? warehouseId;
  final StockEntryLine? initial;
  final Product? preset;

  @override
  ConsumerState<_StockLineEditor> createState() => _StockLineEditorState();
}

class _StockLineEditorState extends ConsumerState<_StockLineEditor> {
  final _formKey = GlobalKey<FormState>();
  final _productController = TextEditingController();
  late final TextEditingController _quantity;
  late final TextEditingController _cost;
  Product? _product;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _quantity = TextEditingController(
      text: initial == null ? '' : '${initial.quantity}',
    );
    _cost = TextEditingController(
      text: initial == null ? '' : _trim(initial.unitCost),
    );
    final preset = widget.preset;
    if (preset != null) _choose(preset);
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void dispose() {
    _productController.dispose();
    _quantity.dispose();
    _cost.dispose();
    super.dispose();
  }

  void _choose(Product product) {
    _product = product;
    _productController.text = product.label(widget.isArabic);
    if (_cost.text.trim().isEmpty || widget.initial == null) {
      _cost.text = _trim(product.costPrice);
    }
  }

  Future<void> _pickProduct(List<Product> products) async {
    final isArabic = widget.isArabic;
    final picked = await showSearchPicker<Product>(
      context,
      title: InventoryStrings.chooseProduct(isArabic),
      searchLabel: AppStrings.search(isArabic),
      items: products,
      labelOf: (p) => p.label(isArabic),
      subtitleOf: (p) =>
          '${p.sku} · ${InventoryStrings.availableTotal(isArabic, '${p.quantity} ${UnitOfMeasure.labelFor(p.unitOfMeasure, isArabic)}')}',
      matches: (p, q) =>
          p.name.toLowerCase().contains(q) ||
          p.nameAr.contains(q) ||
          p.sku.toLowerCase().contains(q),
      emptyLabel: AppStrings.emptyTitle(isArabic),
    );
    if (picked != null) setState(() => _choose(picked));
  }

  StockEntryLine? _build() {
    if (!(_formKey.currentState?.validate() ?? false)) return null;
    final initial = widget.initial;
    final product = _product;
    final quantity = parseIntInput(_quantity.text) ?? 0;
    final cost = parseAmountInput(_cost.text) ?? product?.costPrice ?? 0;

    if (product != null) {
      return StockEntryLine.forProduct(
        product,
        quantity: quantity,
        unitCost: cost,
      ).copyWith(uid: initial?.uid ?? 0);
    }
    if (initial != null) {
      return initial.copyWith(quantity: quantity, unitCost: cost);
    }
    return null;
  }

  void _done({bool addAnother = false}) {
    final line = _build();
    if (line == null) return;
    Navigator.of(context).pop(_LineResult(line, addAnother: addAnother));
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final colors = context.appColors;
    final isIn = widget.type.isIn;
    final asyncProducts = ref.watch(stockProductsProvider);
    final products = (asyncProducts.valueOrNull ?? const <Product>[])
        .where((p) => p.tracksStock && p.isActive && p.numericId != null)
        .toList();

    // The product being edited, before the catalogue loads.
    final initial = widget.initial;
    if (_product == null && initial != null) {
      for (final p in products) {
        if (p.numericId == initial.productId) _product = p;
      }
      _productController.text = initial.label(isArabic);
    }

    final productId = _product?.numericId ?? initial?.productId;
    final warehouseId = widget.warehouseId;
    final detail = productId == null
        ? null
        : ref.watch(productDetailProvider(productId)).valueOrNull;
    final onHand = warehouseId == null ? null : detail?.quantityIn(warehouseId);
    final unit = UnitOfMeasure.labelFor(
      _product?.unitOfMeasure ?? initial?.unitOfMeasure,
      isArabic,
    );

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
                initial == null
                    ? InventoryStrings.addItem(isArabic)
                    : InventoryStrings.editItem(isArabic),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.md),
              if (asyncProducts.isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  child: LinearProgressIndicator(),
                ),
              CustomTextField(
                label: InventoryStrings.product(isArabic),
                readOnly: true,
                controller: _productController,
                prefixIcon: Icons.inventory_2_outlined,
                suffixIcon: const Icon(Icons.search_rounded),
                onTap: products.isEmpty ? null : () => _pickProduct(products),
                validator: (_) => productId == null
                    ? InventoryStrings.productRequired(isArabic)
                    : null,
              ),
              if (onHand != null || detail != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  onHand != null
                      ? InventoryStrings.available(isArabic, '$onHand $unit')
                      : InventoryStrings.availableTotal(
                          isArabic,
                          '${detail?.quantity ?? 0} $unit',
                        ),
                  style: TextStyle(
                    color: !isIn && (onHand ?? 0) <= 0
                        ? colors.error
                        : colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _quantity,
                      label: '${InventoryStrings.quantity(isArabic)} ($unit)',
                      prefixIcon: Icons.numbers_rounded,
                      autofocus: widget.preset != null,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final q = parseIntInput(v);
                        if (q == null || q <= 0) {
                          return InventoryStrings.quantityInvalid(isArabic);
                        }
                        if (!isIn && onHand != null && q > onHand) {
                          return InventoryStrings.exceeds(isArabic);
                        }
                        return null;
                      },
                    ),
                  ),
                  if (isIn) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: CustomTextField(
                        controller: _cost,
                        label: InventoryStrings.unitCost(isArabic),
                        prefixIcon: Icons.payments_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => parseAmountInput(v) == null
                            ? InventoryStrings.unitCostInvalid(isArabic)
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
              if (!isIn) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  InventoryStrings.averageCostNote(isArabic),
                  style: TextStyle(color: colors.textTertiary, fontSize: 12),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  if (initial == null) ...[
                    Expanded(
                      child: CustomPrimaryButton(
                        label: InventoryStrings.saveAndAddAnother(isArabic),
                        icon: Icons.playlist_add_rounded,
                        variant: ButtonVariant.secondary,
                        onPressed: () => _done(addAnother: true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: CustomPrimaryButton(
                      label: InventoryStrings.done(isArabic),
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
