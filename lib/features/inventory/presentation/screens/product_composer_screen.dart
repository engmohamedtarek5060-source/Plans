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
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/stock_controllers.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/product_detail_screen.dart';

/// New product — `Action = CREATE + Entity = products`, with the fields of
/// the website's product form and an optional opening balance.
class ProductComposerScreen extends ConsumerStatefulWidget {
  const ProductComposerScreen({super.key});

  @override
  ConsumerState<ProductComposerScreen> createState() =>
      _ProductComposerScreenState();
}

class _ProductComposerScreenState extends ConsumerState<ProductComposerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _sku = TextEditingController();
  final _category = TextEditingController();
  final _cost = TextEditingController();
  final _price = TextEditingController();
  final _reorder = TextEditingController();
  final _opening = TextEditingController();

  UnitOfMeasure _unit = UnitOfMeasure.each;
  bool _isService = false;
  int? _openingWarehouseId;

  @override
  void initState() {
    super.initState();
    // Live margin preview.
    _cost.addListener(_refresh);
    _price.addListener(_refresh);
    _opening.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [
      _name,
      _nameAr,
      _sku,
      _category,
      _cost,
      _price,
      _reorder,
      _opening,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  NewProduct _product() => NewProduct(
        name: _name.text.trim(),
        nameAr: _nameAr.text.trim(),
        sku: _sku.text.trim(),
        category: _category.text.trim(),
        unitOfMeasure: _unit.code,
        costPrice: parseAmountInput(_cost.text) ?? 0,
        sellingPrice: parseAmountInput(_price.text) ?? 0,
        reorderPoint: _isService ? 0 : (parseIntInput(_reorder.text) ?? 0),
        tracksStock: !_isService,
        openingQuantity: _isService ? 0 : (parseIntInput(_opening.text) ?? 0),
        openingWarehouseId: _openingWarehouseId,
      );

  Future<void> _save(bool isArabic) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;

    final outcome = await ref
        .read(productComposerControllerProvider.notifier)
        .submit(
          _product(),
          openingNote: InventoryStrings.openingReference(isArabic),
        );
    if (!mounted) return;

    switch (outcome) {
      case ProductSaveOutcome.saved:
        final created = ref.read(productComposerControllerProvider).valueOrNull;
        final id = created?.numericId;
        messenger.showSnackBar(
          composerSnack(InventoryStrings.productSaved(isArabic), colors.success),
        );
        if (id != null) {
          unawaited(
            navigator.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ProductDetailScreen(productId: id),
              ),
            ),
          );
        } else {
          navigator.pop();
        }
      case ProductSaveOutcome.openingFailed:
        final error = ref.read(productComposerControllerProvider).error;
        messenger.showSnackBar(
          composerSnack(
            '${InventoryStrings.productSavedOpeningFailed(isArabic)}'
            '${error == null ? '' : '\n${describeError(error, isArabic)}'}',
            colors.warning,
          ),
        );
      case ProductSaveOutcome.failed:
        final error = ref.read(productComposerControllerProvider).error;
        messenger.showSnackBar(
          composerSnack(
            error == null
                ? AppStrings.errorTitle(isArabic)
                : describeError(error, isArabic),
            colors.error,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final policy = ref.watch(accessPolicyProvider);
    final isSaving = ref.watch(productComposerControllerProvider).isLoading;
    final productExists =
        ref.read(productComposerControllerProvider.notifier).created != null;

    if (!policy.allows(ErpEntity.product, ErpAction.create)) {
      return Scaffold(
        body: PremiumBackground(
          child: SafeArea(
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ComposerBackButton(),
                  Expanded(
                    child: EmptyState(
                      title: InventoryStrings.notAllowed(isArabic),
                      subtitle: InventoryStrings.notAllowedProduct(isArabic),
                      icon: Icons.lock_outline_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final categories = <String>{
      for (final p in ref.watch(stockProductsProvider).valueOrNull ??
          const <Product>[])
        if (p.category.trim().isNotEmpty) p.category.trim(),
    }.toList()
      ..sort();
    final warehouses =
        ref.watch(warehousesProvider).valueOrNull ?? const <Warehouse>[];
    if (_openingWarehouseId == null && warehouses.isNotEmpty) {
      _openingWarehouseId = warehouses.first.id;
    }

    final draft = _product();
    final belowCost = draft.sellingPrice > 0 &&
        draft.costPrice > 0 &&
        draft.sellingPrice < draft.costPrice;

    return PopScope(
      canPop: !isSaving,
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
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ComposerBackButton(enabled: !isSaving),
                              const SizedBox(height: AppSpacing.md),
                              ScreenHeader(
                                title: InventoryStrings.newProduct(isArabic),
                                subtitle:
                                    InventoryStrings.productSubtitle(isArabic),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              ComposerStepCard(
                                number: 1,
                                title: InventoryStrings.stepIdentity(isArabic),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CustomTextField(
                                      controller: _name,
                                      label: AppStrings.productName(isArabic),
                                      prefixIcon: Icons.label_outline_rounded,
                                      readOnly: isSaving || productExists,
                                      validator: (v) => Validators.requiredText(
                                        v,
                                        message: AppStrings.productNameRequired(
                                          isArabic,
                                        ),
                                        minLength: NewProduct.minNameLength,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    CustomTextField(
                                      controller: _nameAr,
                                      label: AppStrings.productNameAr(isArabic),
                                      prefixIcon: Icons.translate_rounded,
                                      readOnly: isSaving || productExists,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    CustomTextField(
                                      controller: _sku,
                                      label: AppStrings.sku(isArabic),
                                      prefixIcon: Icons.qr_code_2_rounded,
                                      readOnly: isSaving || productExists,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    CustomTextField(
                                      controller: _category,
                                      label: AppStrings.productCategory(
                                        isArabic,
                                      ),
                                      prefixIcon: Icons.category_outlined,
                                      readOnly: isSaving || productExists,
                                      validator: (v) => Validators.requiredText(
                                        v,
                                        message:
                                            AppStrings.productCategoryRequired(
                                          isArabic,
                                        ),
                                      ),
                                    ),
                                    if (categories.isNotEmpty) ...[
                                      const SizedBox(height: AppSpacing.xs),
                                      Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: AppSpacing.xs,
                                        children: [
                                          for (final c in categories)
                                            ActionChip(
                                              label: Text(c),
                                              onPressed: isSaving ||
                                                      productExists
                                                  ? null
                                                  : () => setState(
                                                        () =>
                                                            _category.text = c,
                                                      ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: AppSpacing.md),
                                    SwitchListTile.adaptive(
                                      contentPadding: EdgeInsets.zero,
                                      value: _isService,
                                      onChanged: isSaving || productExists
                                          ? null
                                          : (v) => setState(() {
                                                _isService = v;
                                                if (v) {
                                                  _unit = UnitOfMeasure.hour;
                                                }
                                              }),
                                      title: Text(
                                        InventoryStrings.isService(isArabic),
                                      ),
                                      subtitle: Text(
                                        InventoryStrings.isServiceHint(
                                          isArabic,
                                        ),
                                        style: TextStyle(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      InventoryStrings.unit(isArabic),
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
                                        for (final unit in UnitOfMeasure.values)
                                          ChoiceChip(
                                            label: Text(unit.label(isArabic)),
                                            selected: _unit == unit,
                                            onSelected: isSaving ||
                                                    productExists
                                                ? null
                                                : (_) => setState(
                                                      () => _unit = unit,
                                                    ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ComposerStepCard(
                                number: 2,
                                title: InventoryStrings.stepPricing(isArabic),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: CustomTextField(
                                            controller: _cost,
                                            label: AppStrings.costPrice(
                                              isArabic,
                                            ),
                                            readOnly:
                                                isSaving || productExists,
                                            keyboardType:
                                                const TextInputType
                                                    .numberWithOptions(
                                              decimal: true,
                                            ),
                                            validator: (v) =>
                                                Validators.optionalAmount(
                                              v,
                                              message: AppStrings.priceRequired(
                                                isArabic,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: CustomTextField(
                                            controller: _price,
                                            label: AppStrings.sellingPrice(
                                              isArabic,
                                            ),
                                            readOnly:
                                                isSaving || productExists,
                                            keyboardType:
                                                const TextInputType
                                                    .numberWithOptions(
                                              decimal: true,
                                            ),
                                            validator: (v) =>
                                                parseAmountInput(v) == null
                                                    ? AppStrings.priceRequired(
                                                        isArabic,
                                                      )
                                                    : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    ComposerSummaryRow(
                                      label: InventoryStrings.margin(isArabic),
                                      value: draft.sellingPrice > 0
                                          ? Formatters.percent(
                                              draft.margin,
                                              locale: locale,
                                            )
                                          : '—',
                                      valueColor: belowCost
                                          ? colors.error
                                          : colors.success,
                                    ),
                                    if (belowCost)
                                      Text(
                                        InventoryStrings.priceBelowCost(
                                          isArabic,
                                        ),
                                        style: TextStyle(color: colors.error),
                                      ),
                                  ],
                                ),
                              ),
                              if (!_isService) ...[
                                const SizedBox(height: AppSpacing.md),
                                ComposerStepCard(
                                  number: 3,
                                  title: InventoryStrings.stepStock(isArabic),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      CustomTextField(
                                        controller: _reorder,
                                        label: AppStrings.reorderPoint(
                                          isArabic,
                                        ),
                                        prefixIcon:
                                            Icons.warning_amber_rounded,
                                        readOnly: isSaving || productExists,
                                        keyboardType: TextInputType.number,
                                        validator: (v) =>
                                            Validators.optionalInteger(
                                          v,
                                          message:
                                              AppStrings.wholeNumberRequired(
                                            isArabic,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.md),
                                      CustomTextField(
                                        controller: _opening,
                                        label: InventoryStrings.openingQuantity(
                                          isArabic,
                                        ),
                                        prefixIcon: Icons.move_to_inbox_rounded,
                                        readOnly: isSaving,
                                        keyboardType: TextInputType.number,
                                        validator: (v) =>
                                            Validators.optionalInteger(
                                          v,
                                          message:
                                              AppStrings.wholeNumberRequired(
                                            isArabic,
                                          ),
                                        ),
                                      ),
                                      if (draft.openingQuantity > 0 &&
                                          warehouses.isNotEmpty) ...[
                                        const SizedBox(height: AppSpacing.md),
                                        DropdownButtonFormField<int>(
                                          initialValue: _openingWarehouseId,
                                          isExpanded: true,
                                          decoration: InputDecoration(
                                            labelText: InventoryStrings
                                                .openingWarehouse(isArabic),
                                            prefixIcon: const Icon(
                                              Icons.warehouse_outlined,
                                              size: 20,
                                            ),
                                          ),
                                          items: [
                                            for (final w in warehouses)
                                              DropdownMenuItem<int>(
                                                value: w.id,
                                                child: Text(
                                                  w.label(isArabic),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                          onChanged: isSaving
                                              ? null
                                              : (v) => setState(
                                                    () =>
                                                        _openingWarehouseId = v,
                                                  ),
                                        ),
                                        const SizedBox(height: AppSpacing.xs),
                                        Text(
                                          InventoryStrings.openingNote(
                                            isArabic,
                                          ),
                                          style: TextStyle(
                                            color: colors.textTertiary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.lg),
                            ],
                          ),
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
                      label: AppStrings.saveProduct(isArabic),
                      icon: Icons.check_rounded,
                      useGradient: true,
                      isLoading: isSaving,
                      onPressed: isSaving ? null : () => _save(isArabic),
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
}
