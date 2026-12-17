import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_chip.dart';
import 'package:saudiaaaa/core/widgets/composer_parts.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/kpi_card.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/stock_controllers.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';
import 'package:saudiaaaa/features/inventory/presentation/widgets/stock_movement_tile.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

/// The stock register — every receipt and issue, newest first, like the
/// website's stock-movement report. Pass [productId] for one product's.
class StockMovementsScreen extends ConsumerStatefulWidget {
  const StockMovementsScreen({super.key, this.productId, this.title});

  final int? productId;
  final String? title;

  @override
  ConsumerState<StockMovementsScreen> createState() =>
      _StockMovementsScreenState();
}

class _StockMovementsScreenState extends ConsumerState<StockMovementsScreen> {
  StockMovementType? _type;
  String _query = '';

  bool _matches(StockMovement m) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return m.productName.toLowerCase().contains(q) ||
        m.productNameAr.contains(_query.trim()) ||
        m.sku.toLowerCase().contains(q) ||
        m.number.toLowerCase().contains(q) ||
        (m.reference?.toLowerCase().contains(q) ?? false) ||
        m.warehouseName.toLowerCase().contains(q) ||
        m.warehouseNameAr.contains(_query.trim());
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    // One fetch for both chips: the type filter is applied on the client.
    final StockMovementsQuery query = (productId: widget.productId, type: null);
    final asyncMovements = ref.watch(stockMovementsProvider(query));
    final canCreate =
        canOfferErpAction(ref, ErpEntity.stockMovement, ErpAction.create);

    return Scaffold(
      floatingActionButton: canCreate && widget.productId == null
          ? FloatingActionButton.extended(
              heroTag: 'new-stock-movement',
              onPressed: () => openErpAction(
                context,
                ref,
                ErpEntity.stockMovement,
                ErpAction.create,
                isArabic: isArabic,
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(InventoryStrings.newMovement(isArabic)),
            )
          : null,
      body: PremiumBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(stockMovementsProvider(query));
              await ref.read(stockMovementsProvider(query).future);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: AppSpacing.screenPadding,
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const ComposerBackButton(),
                      const SizedBox(height: AppSpacing.md),
                      ScreenHeader(
                        title:
                            widget.title ?? InventoryStrings.movements(isArabic),
                        subtitle: widget.title == null
                            ? InventoryStrings.registerSubtitle(isArabic)
                            : InventoryStrings.movements(isArabic),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (asyncMovements.valueOrNull case final all?) ...[
                        _Kpis(
                          movements: all,
                          isArabic: isArabic,
                          locale: locale,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            AppChip(
                              label: InventoryStrings.all(isArabic),
                              isSelected: _type == null,
                              onTap: () => setState(() => _type = null),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppChip(
                              label: InventoryStrings.receipts(isArabic),
                              isSelected: _type == StockMovementType.stockIn,
                              onTap: () => setState(
                                () => _type = StockMovementType.stockIn,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AppChip(
                              label: InventoryStrings.issues(isArabic),
                              isSelected: _type == StockMovementType.stockOut,
                              onTap: () => setState(
                                () => _type = StockMovementType.stockOut,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CustomTextField(
                        label: AppStrings.search(isArabic),
                        prefixIcon: Icons.search_rounded,
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ]),
                  ),
                ),
                ...asyncMovements.when<List<Widget>>(
                  loading: () => const [
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      sliver: SliverToBoxAdapter(child: ListSkeleton()),
                    ),
                  ],
                  error: (error, _) => [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorState(
                        message: describeError(error, isArabic),
                        retryLabel: AppStrings.retry(isArabic),
                        onRetry: () =>
                            ref.invalidate(stockMovementsProvider(query)),
                      ),
                    ),
                  ],
                  data: (all) {
                    final rows = all
                        .where((m) => _type == null || m.type == _type)
                        .where(_matches)
                        .toList();
                    if (rows.isEmpty) {
                      return [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyState(
                            title: InventoryStrings.noMovements(isArabic),
                            subtitle: InventoryStrings.noMovementsHint(isArabic),
                            icon: Icons.swap_vert_rounded,
                          ),
                        ),
                      ];
                    }
                    return [
                      SliverPadding(
                        padding: AppSpacing.screenPadding.copyWith(top: 0),
                        sliver: SliverList.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) => StockMovementTile(
                            movement: rows[index],
                            isArabic: isArabic,
                            showProduct: widget.productId == null,
                          ),
                        ),
                      ),
                    ];
                  },
                ),
                SliverPadding(
                  padding: EdgeInsets.only(
                    bottom: canCreate ? 96 : AppSpacing.xl,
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

class _Kpis extends StatelessWidget {
  const _Kpis({
    required this.movements,
    required this.isArabic,
    required this.locale,
  });

  final List<StockMovement> movements;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    var inValue = 0.0;
    var outValue = 0.0;
    for (final m in movements) {
      if (m.isIn) {
        inValue += m.value;
      } else {
        outValue += m.value;
      }
    }
    return Row(
      children: [
        Expanded(
          child: KpiCard(
            title: InventoryStrings.receipts(isArabic),
            value: Formatters.currency(inValue, locale: locale),
            icon: Icons.south_west_rounded,
            accentColor: colors.success,
            compact: true,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: KpiCard(
            title: InventoryStrings.issues(isArabic),
            value: Formatters.currency(outValue, locale: locale),
            icon: Icons.north_east_rounded,
            accentColor: colors.error,
            compact: true,
          ),
        ),
      ],
    );
  }
}
