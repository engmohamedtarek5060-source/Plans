import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/responsive/responsive.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_effects.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/app_chip.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_providers.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_format.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/screens/pos_receipt_screen.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_cart_panel.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_checkout_sheet.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_product_tile.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_sales_history_sheet.dart';

/// The till: catalogue on one side, cart on the other.
///
/// Full screen rather than a shell tab, so a tablet on a counter gets the
/// whole width: catalogue and cart side by side from [_twoPaneWidth] up; on a
/// phone the cart lives in a bar at the bottom and opens as a sheet.
///
/// Works with a barcode scanner out of the box: scanners type the code and
/// press Enter, and Enter in the search box adds the product with that SKU.
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  static const double _twoPaneWidth = 840;
  static const double _cartPaneWidth = 380;

  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// Tablets and up: where a hardware scanner is likely and the on-screen
  /// keyboard does not hide the catalogue.
  bool get _isWide =>
      MediaQuery.sizeOf(context).width >= Responsive.mediumBreakpoint;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: isError ? context.appColors.error : null,
        ),
      );
  }

  void _add(Product product, bool isArabic) {
    final added = ref.read(posControllerProvider.notifier).add(product);
    if (!added && product.quantity > 0) {
      _showSnack(PosStrings.stockLimitReached(isArabic));
    }
  }

  /// Enter in the search box: a scanned or typed code adds its product.
  void _submitCode(String value, List<Product> catalogue, bool isArabic) {
    final code = value.trim();
    if (code.isEmpty) return;
    final product = productForCode(catalogue, code);
    if (product == null) {
      _showSnack(PosStrings.codeNotFound(isArabic, code), isError: true);
    } else {
      _add(product, isArabic);
      _search.clear();
      ref.read(posControllerProvider.notifier).setQuery('');
    }
    // Ready for the next scan.
    if (_isWide) _searchFocus.requestFocus();
  }

  Future<bool> _confirmDiscard(bool isArabic) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(PosStrings.discardSaleTitle(isArabic)),
        content: Text(PosStrings.discardSaleBody(isArabic)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(PosStrings.keep(isArabic)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(PosStrings.discard(isArabic)),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _checkout() async {
    ref.read(posControllerProvider.notifier).clearError();
    final receipt = await PosCheckoutSheet.show(context);
    if (receipt == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PosReceiptScreen(receipt: receipt, justCompleted: true),
      ),
    );
    if (mounted && _isWide) _searchFocus.requestFocus();
  }

  Future<void> _openCartSheet() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheetContext) => FractionallySizedBox(
          heightFactor: 0.88,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: PosCartPanel(
              onCheckout: () {
                Navigator.of(sheetContext).pop();
                _checkout();
              },
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final cartIsEmpty =
        ref.watch(posControllerProvider.select((s) => s.cart.isEmpty));

    return PopScope(
      // A sale in progress is not dropped by a stray back gesture.
      canPop: cartIsEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard(isArabic);
        if (!discard || !context.mounted) return;
        ref.read(posControllerProvider.notifier).clear();
        Navigator.of(context).pop();
      },
      child: Scaffold(
        body: PremiumBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final twoPane = constraints.maxWidth >= _twoPaneWidth;
                final catalogue = _CataloguePane(
                  isArabic: isArabic,
                  wide: _isWide,
                  search: _search,
                  searchFocus: _searchFocus,
                  onAdd: (product) => _add(product, isArabic),
                  onSubmitCode: (value, products) =>
                      _submitCode(value, products, isArabic),
                );

                return Column(
                  children: [
                    _PosHeader(isArabic: isArabic),
                    Expanded(
                      child: twoPane
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: catalogue),
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: AppSpacing.md,
                                    bottom: AppSpacing.md,
                                  ),
                                  child: SizedBox(
                                    width: _cartPaneWidth,
                                    child: AppCard(
                                      child: PosCartPanel(
                                        onCheckout: _checkout,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : catalogue,
                    ),
                    if (!twoPane)
                      _CartBar(
                        isArabic: isArabic,
                        onOpenCart: _openCartSheet,
                        onCheckout: _checkout,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PosHeader extends ConsumerWidget {
  const _PosHeader({required this.isArabic});

  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final summary = ref
        .watch(posTodaySalesProvider)
        .whenOrNull(data: PosDaySummary.of);
    final String subtitle;
    if (summary == null) {
      subtitle = PosStrings.subtitle(isArabic);
    } else {
      final total = posMoney(summary.total, locale: locale);
      final figures = PosStrings.todaySummary(isArabic, summary.count, total);
      subtitle = '${PosStrings.todaySales(isArabic)}: $figures';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: GlassSurface(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        borderRadius: BorderRadius.circular(20),
        child: Row(
          children: [
            const BackButton(),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppEffects.glowShadow(
                  AppColors.brandPrimary,
                  blur: 14,
                ),
              ),
              child: const Icon(
                Icons.point_of_sale_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    PosStrings.title(isArabic),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: PosStrings.todaySales(isArabic),
              onPressed: () => PosSalesHistorySheet.show(context),
              icon: const Icon(Icons.receipt_long_outlined),
            ),
            IconButton(
              tooltip: PosStrings.refresh(isArabic),
              onPressed: () {
                ref
                  ..invalidate(posCatalogProvider)
                  ..invalidate(posTodaySalesProvider);
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _CataloguePane extends ConsumerWidget {
  const _CataloguePane({
    required this.isArabic,
    required this.wide,
    required this.search,
    required this.searchFocus,
    required this.onAdd,
    required this.onSubmitCode,
  });

  final bool isArabic;
  final bool wide;
  final TextEditingController search;
  final FocusNode searchFocus;
  final ValueChanged<Product> onAdd;
  final void Function(String value, List<Product> catalogue) onSubmitCode;

  /// Roughly one column per this many pixels, between two and six.
  static const double _tileWidth = 172;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = isArabic ? 'ar' : 'en';
    final catalogue = ref.watch(posCatalogProvider);
    final query = ref.watch(posControllerProvider.select((s) => s.query));
    final category =
        ref.watch(posControllerProvider.select((s) => s.category));
    final cart = ref.watch(posControllerProvider.select((s) => s.cart));
    final controller = ref.read(posControllerProvider.notifier);
    final products = catalogue.valueOrNull ?? const <Product>[];
    final categories = catalogueCategories(products, isArabic);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: TextField(
            controller: search,
            focusNode: searchFocus,
            // On a counter tablet the box waits for the scanner; on a phone
            // the keyboard would cover the products.
            autofocus: wide,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: controller.setQuery,
            onSubmitted: (value) => onSubmitCode(value, products),
            decoration: InputDecoration(
              hintText: PosStrings.searchHint(isArabic),
              prefixIcon: const Icon(Icons.qr_code_scanner_rounded),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: AppStrings.cancel(isArabic),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        search.clear();
                        controller.setQuery('');
                      },
                    ),
            ),
          ),
        ),
        if (categories.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              children: [
                for (final option in <String?>[null, ...categories])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.xs,
                    ),
                    child: Center(
                      child: AppChip(
                        label: option ?? PosStrings.allCategories(isArabic),
                        isSelected: option == category,
                        onTap: () => controller.setCategory(option),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          // A refresh (after each sale) keeps the grid on screen instead of
          // flashing the skeleton.
          child: catalogue.when(
            loading: () => const _CatalogueSkeleton(),
            error: (error, _) => ErrorState(
              message: describeError(error, isArabic),
              retryLabel: AppStrings.retry(isArabic),
              onRetry: () => ref.invalidate(posCatalogProvider),
            ),
            data: (all) {
              final shown = filterCatalogue(
                all,
                isArabic: isArabic,
                query: query,
                category: category,
              );
              if (shown.isEmpty) {
                return EmptyState(
                  title: PosStrings.noProductsTitle(isArabic),
                  subtitle: PosStrings.noProductsSubtitle(isArabic),
                  icon: Icons.search_off_rounded,
                );
              }
              return LayoutBuilder(
                builder: (context, constraints) {
                  final columns = math.max(
                    2,
                    math.min(6, (constraints.maxWidth / _tileWidth).floor()),
                  );
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(posCatalogProvider.future),
                    child: GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: AppSpacing.sm,
                        crossAxisSpacing: AppSpacing.sm,
                        mainAxisExtent: PosProductTile.height,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final product = shown[index];
                        return PosProductTile(
                          product: product,
                          inCart: cart.quantityOf(product.id),
                          isArabic: isArabic,
                          locale: locale,
                          onTap: () => onAdd(product),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CatalogueSkeleton extends StatelessWidget {
  const _CatalogueSkeleton();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisExtent: PosProductTile.height,
      ),
      itemCount: 8,
      itemBuilder: (_, _) => const SkeletonLoader(
        height: PosProductTile.height,
        borderRadius: AppSpacing.cardRadius,
      ),
    );
  }
}

/// The phone's cart: a summary bar that opens the full cart.
class _CartBar extends ConsumerWidget {
  const _CartBar({
    required this.isArabic,
    required this.onOpenCart,
    required this.onCheckout,
  });

  final bool isArabic;
  final VoidCallback onOpenCart;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final cart = ref.watch(posControllerProvider.select((s) => s.cart));
    final total = cart.totals.total;
    final canPay = cart.problem == null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.sm),
        borderRadius: BorderRadius.circular(20),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onOpenCart,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    children: [
                      Badge(
                        isLabelVisible: !cart.isEmpty,
                        label: Text('${cart.itemCount}'),
                        backgroundColor: AppColors.brandPrimary,
                        child: Icon(
                          Icons.shopping_cart_outlined,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              cart.isEmpty
                                  ? PosStrings.emptyCartSubtitle(isArabic)
                                  : PosStrings.items(isArabic, cart.itemCount),
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              posMoney(total, locale: locale),
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: colors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            CustomPrimaryButton(
              label: PosStrings.pay(isArabic),
              icon: Icons.point_of_sale_rounded,
              useGradient: true,
              isExpanded: false,
              // A stale cart (stock or discount) is fixed in the cart sheet.
              onPressed: cart.isEmpty
                  ? null
                  : (canPay ? onCheckout : onOpenCart),
            ),
          ],
        ),
      ),
    );
  }
}
