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
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/stock_controllers.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/stock_entry_composer_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/stock_movements_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/widgets/stock_movement_tile.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

/// One product: its numbers, where its stock sits, its latest movements, and
/// "add" / "issue" straight from here.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final int productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final asyncProduct = ref.watch(productDetailProvider(productId));

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: asyncProduct.when(
            loading: () => const Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ComposerBackButton(),
                  SizedBox(height: AppSpacing.md),
                  Expanded(child: KpiSkeletonGrid()),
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
                          ref.invalidate(productDetailProvider(productId)),
                    ),
                  ),
                ],
              ),
            ),
            data: (product) => RefreshIndicator(
              onRefresh: () async {
                ref
                  ..invalidate(productDetailProvider(productId))
                  ..invalidate(stockMovementsProvider);
                await ref.read(productDetailProvider(productId).future);
              },
              child: _Body(product: product, isArabic: isArabic),
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.product, required this.isArabic});

  final Product product;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final locale = isArabic ? 'ar' : 'en';
    final unit = UnitOfMeasure.labelFor(product.unitOfMeasure, isArabic);
    final canMove =
        canOfferErpAction(ref, ErpEntity.stockMovement, ErpAction.create) &&
            product.tracksStock;
    // The stock register is the storekeeper's; a sales rep or a cashier
    // reads the product and its stock, not its movements.
    final canSeeMovements =
        canOfferErpAction(ref, ErpEntity.stockMovement, ErpAction.list);
    final asyncMovements = canSeeMovements
        ? ref.watch(
            stockMovementsProvider((productId: product.numericId, type: null)),
          )
        : null;

    final statusColor = switch (product.status) {
      StockStatus.inStock => colors.success,
      StockStatus.lowStock => colors.warning,
      StockStatus.outOfStock => colors.error,
    };
    final statusLabel = !product.tracksStock
        ? InventoryStrings.service(isArabic)
        : switch (product.status) {
            StockStatus.inStock => InventoryStrings.inStock(isArabic),
            StockStatus.lowStock => InventoryStrings.low(isArabic),
            StockStatus.outOfStock => InventoryStrings.out(isArabic),
          };

    Widget metric(String label, String value, {Color? color}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: color ?? colors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        );

    void openEntry(bool isIn) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StockEntryComposerScreen(
              initialType:
                  isIn ? StockMovementType.stockIn : StockMovementType.stockOut,
              initialProduct: product,
            ),
          ),
        );

    final margin = product.unitPrice <= 0
        ? null
        : (product.unitPrice - product.costPrice) / product.unitPrice;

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      product.tracksStock
                          ? Icons.inventory_2_rounded
                          : Icons.handyman_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.label(isArabic),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.sku} · ${product.category} · $unit',
                          style: TextStyle(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(label: statusLabel, color: statusColor),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (product.tracksStock) ...[
                Row(
                  children: [
                    metric(
                      InventoryStrings.onHand(isArabic),
                      '${product.quantity} $unit',
                      color: statusColor,
                    ),
                    metric(
                      InventoryStrings.reorderAt(isArabic),
                      '${product.minQuantity}',
                    ),
                    metric(
                      InventoryStrings.stockAtCost(isArabic),
                      Formatters.currency(product.costValue, locale: locale),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Row(
                children: [
                  metric(
                    InventoryStrings.averageCost(isArabic),
                    Formatters.currency(product.costPrice, locale: locale),
                  ),
                  metric(
                    InventoryStrings.sellingPrice(isArabic),
                    Formatters.currency(product.unitPrice, locale: locale),
                  ),
                  metric(
                    InventoryStrings.margin(isArabic),
                    margin == null
                        ? '—'
                        : Formatters.percent(margin, locale: locale),
                    color: (margin ?? 0) < 0 ? colors.error : colors.success,
                  ),
                ],
              ),
              if (!product.tracksStock) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  InventoryStrings.serviceNote(isArabic),
                  style: TextStyle(color: colors.textSecondary),
                ),
              ],
            ],
          ),
        ),
        if (canMove) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: CustomPrimaryButton(
                  label: InventoryStrings.addStock(isArabic),
                  icon: Icons.move_to_inbox_rounded,
                  useGradient: true,
                  onPressed: () => openEntry(true),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: CustomPrimaryButton(
                  label: InventoryStrings.issueStock(isArabic),
                  icon: Icons.outbox_rounded,
                  variant: ButtonVariant.secondary,
                  onPressed:
                      product.quantity > 0 ? () => openEntry(false) : null,
                ),
              ),
            ],
          ),
        ],
        if (product.tracksStock) ...[
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(title: InventoryStrings.byWarehouse(isArabic)),
          if (product.byWarehouse.isEmpty)
            Text(
              InventoryStrings.noSplit(isArabic),
              style: TextStyle(color: colors.textSecondary),
            )
          else
            for (final row in product.byWarehouse)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warehouse_outlined,
                        color: AppColors.brandPrimary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: Text(row.label(isArabic))),
                      Text(
                        '${row.quantity} $unit',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: AppSpacing.lg),
          if (asyncMovements != null) ...[
            SectionHeader(
              title: InventoryStrings.recentMovements(isArabic),
              actionLabel: InventoryStrings.viewAllMovements(isArabic),
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => StockMovementsScreen(
                    productId: product.numericId,
                    title: product.label(isArabic),
                  ),
                ),
              ),
            ),
            asyncMovements.when(
              loading: () => const ListSkeleton(itemCount: 3),
              error: (error, _) => ErrorState(
                message: describeError(error, isArabic),
                retryLabel: AppStrings.retry(isArabic),
                onRetry: () => ref.invalidate(stockMovementsProvider),
              ),
              data: (movements) => movements.isEmpty
                  ? Text(
                      InventoryStrings.noMovements(isArabic),
                      style: TextStyle(color: colors.textSecondary),
                    )
                  : Column(
                      children: [
                        for (final m in movements.take(10))
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: StockMovementTile(
                              movement: m,
                              isArabic: isArabic,
                              showProduct: false,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}
