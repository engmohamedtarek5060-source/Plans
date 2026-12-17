import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';

/// One product on the till's grid: tap to add a unit.
class PosProductTile extends StatelessWidget {
  const PosProductTile({
    super.key,
    required this.product,
    required this.inCart,
    required this.isArabic,
    required this.locale,
    required this.onTap,
  });

  final Product product;

  /// Units of this product already in the cart.
  final int inCart;
  final bool isArabic;
  final String locale;
  final VoidCallback onTap;

  /// Room for icon, two lines of name, SKU, price and stock across the app's
  /// text-scale range.
  static const double height = 172;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final soldOut = product.quantity <= 0;
    final remaining = product.quantity - inCart;
    final atLimit = !soldOut && remaining <= 0;
    final stockColor = soldOut || atLimit
        ? colors.error
        : (product.status == StockStatus.lowStock
            ? colors.warning
            : colors.success);
    final stockLabel = soldOut
        ? PosStrings.outOfStock(isArabic)
        : (atLimit
            ? PosStrings.stockLimitReached(isArabic)
            : PosStrings.inStock(isArabic, remaining));

    return Semantics(
      button: true,
      enabled: !soldOut,
      label: isArabic ? product.nameAr : product.name,
      child: Opacity(
        opacity: soldOut ? 0.5 : 1,
        child: AppCard(
          onTap: soldOut
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          padding: const EdgeInsets.all(AppSpacing.sm),
          borderColor: inCart > 0
              ? AppColors.brandPrimary.withValues(alpha: 0.55)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      size: 18,
                      color: AppColors.brandPrimary,
                    ),
                  ),
                  const Spacer(),
                  if (inCart > 0) _InCartBadge(count: inCart),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? product.nameAr : product.name,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                product.sku,
                textDirection: TextDirection.ltr,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textTertiary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                Formatters.currency(product.unitPrice, locale: locale),
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.brandPrimary,
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                stockLabel,
                style: TextStyle(
                  color: stockColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InCartBadge extends StatelessWidget {
  const _InCartBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '×$count',
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
