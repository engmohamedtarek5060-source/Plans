import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/formatters.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/unit_of_measure.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';

/// One row of the stock register: direction, product, warehouse, reference,
/// signed quantity and value.
class StockMovementTile extends StatelessWidget {
  const StockMovementTile({
    super.key,
    required this.movement,
    required this.isArabic,
    this.showProduct = true,
  });

  final StockMovement movement;
  final bool isArabic;

  /// False on a product's own detail, where the name would repeat.
  final bool showProduct;

  static String _qty(double q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final locale = isArabic ? 'ar' : 'en';
    final isIn = movement.isIn;
    final color = isIn ? colors.success : colors.error;
    final unit = UnitOfMeasure.labelFor(movement.unitOfMeasure, isArabic);
    final details = [
      movement.warehouseLabel(isArabic),
      if (movement.reference != null) movement.reference!,
      Formatters.date(movement.date, locale: locale),
    ].where((s) => s.trim().isNotEmpty).join(' · ');

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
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
                  showProduct
                      ? movement.productLabel(isArabic)
                      : (movement.type?.label(isArabic) ?? movement.rawType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.textSecondary),
                ),
                if (movement.notes != null || movement.createdByName != null)
                  Text(
                    [
                      if (movement.notes != null) movement.notes!,
                      if (movement.createdByName != null)
                        InventoryStrings.by(isArabic, movement.createdByName!),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: colors.textTertiary),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIn ? '+' : '−'}${_qty(movement.quantity)} $unit',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                Formatters.currency(movement.value, locale: locale),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
