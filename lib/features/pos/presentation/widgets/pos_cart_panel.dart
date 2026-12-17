import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_format.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_discount_dialog.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_quantity_stepper.dart';

/// The cart: lines, discount, totals and the pay button.
///
/// Fills the height it is given — the side pane on a tablet, a bottom sheet
/// on a phone.
class PosCartPanel extends ConsumerWidget {
  const PosCartPanel({super.key, required this.onCheckout});

  final VoidCallback onCheckout;

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    bool isArabic,
  ) async {
    final controller = ref.read(posControllerProvider.notifier);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(PosStrings.clearCartTitle(isArabic)),
        content: Text(PosStrings.clearCartBody(isArabic)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppStrings.cancel(isArabic)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(PosStrings.clearCart(isArabic)),
          ),
        ],
      ),
    );
    if (confirmed ?? false) controller.clear();
  }

  Future<void> _editDiscount(
    BuildContext context,
    WidgetRef ref,
    PosCart cart,
    bool isArabic,
  ) async {
    final controller = ref.read(posControllerProvider.notifier);
    final discount = await PosDiscountDialog.show(
      context,
      initial: cart.discount,
      subtotal: cart.subtotal,
      isArabic: isArabic,
    );
    if (discount != null) controller.setDiscount(discount);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final cart = ref.watch(posControllerProvider.select((s) => s.cart));
    final controller = ref.read(posControllerProvider.notifier);
    final totals = cart.totals;
    final problem = cart.problem;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              PosStrings.cart(isArabic),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (!cart.isEmpty)
              StatusBadge(
                label: PosStrings.items(isArabic, cart.itemCount),
                color: AppColors.brandPrimary,
                compact: true,
              ),
            const Spacer(),
            if (!cart.isEmpty)
              TextButton.icon(
                onPressed: () => _confirmClear(context, ref, isArabic),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: Text(PosStrings.clearCart(isArabic)),
                style: TextButton.styleFrom(foregroundColor: colors.error),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: cart.isEmpty
              ? _EmptyCart(isArabic: isArabic)
              : ListView.separated(
                  itemCount: cart.lines.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final line = cart.lines[index];
                    return _CartLineTile(
                      key: ValueKey('pos-line-${line.productId}'),
                      line: line,
                      isArabic: isArabic,
                      locale: locale,
                      onIncrement: line.atStockLimit
                          ? null
                          : () => controller.increment(line.productId),
                      onDecrement: () => controller.decrement(line.productId),
                      onRemove: () => controller.remove(line.productId),
                    );
                  },
                ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _DiscountRow(
          cart: cart,
          discountAmount: totals.discount,
          isArabic: isArabic,
          locale: locale,
          onTap: cart.isEmpty
              ? null
              : () => _editDiscount(context, ref, cart, isArabic),
        ),
        const SizedBox(height: AppSpacing.xs),
        _TotalRow(
          label: PosStrings.subtotal(isArabic),
          value: posMoney(totals.subtotal, locale: locale),
        ),
        if (totals.discount > 0)
          _TotalRow(
            label: PosStrings.discount(isArabic),
            value: '− ${posMoney(totals.discount, locale: locale)}',
            color: colors.success,
          ),
        _TotalRow(
          label: PosStrings.vat(isArabic),
          value: posMoney(totals.vat, locale: locale),
        ),
        const Divider(height: AppSpacing.md),
        _TotalRow(
          label: PosStrings.total(isArabic),
          value: posMoney(totals.total, locale: locale),
          emphasized: true,
        ),
        if (problem != null && problem != PosProblem.emptyCart) ...[
          const SizedBox(height: AppSpacing.xs),
          PosNotice(message: problem.message(isArabic)),
        ],
        const SizedBox(height: AppSpacing.sm),
        CustomPrimaryButton(
          label: PosStrings.pay(isArabic),
          icon: Icons.point_of_sale_rounded,
          useGradient: true,
          size: ButtonSize.lg,
          onPressed: problem == null ? onCheckout : null,
        ),
      ],
    );
  }
}

/// A red line of explanation above a disabled action.
class PosNotice extends StatelessWidget {
  const PosNotice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        border: Border.all(color: colors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: colors.error),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.error,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.isArabic});

  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 44,
              color: AppColors.brandPrimary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              PosStrings.emptyCartTitle(isArabic),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              PosStrings.emptyCartSubtitle(isArabic),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartLineTile extends StatelessWidget {
  const _CartLineTile({
    super.key,
    required this.line,
    required this.isArabic,
    required this.locale,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
  });

  final PosCartLine line;
  final bool isArabic;
  final String locale;
  final VoidCallback? onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Dismissible(
      key: ValueKey('pos-dismiss-${line.productId}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.error,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: AppCard(
        elevated: false,
        padding: const EdgeInsets.all(AppSpacing.sm),
        borderColor: line.exceedsStock ? colors.error : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.label(isArabic),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${posMoney(line.unitPrice, locale: locale)} × '
                    '${line.quantity}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (line.exceedsStock)
                    Text(
                      PosStrings.available(isArabic, line.stock),
                      style: TextStyle(
                        color: colors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PosQuantityStepper(
                  quantity: line.quantity,
                  onIncrement: onIncrement,
                  onDecrement: onDecrement,
                  isArabic: isArabic,
                ),
                const SizedBox(height: 4),
                Text(
                  posMoney(line.gross, locale: locale),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscountRow extends StatelessWidget {
  const _DiscountRow({
    required this.cart,
    required this.discountAmount,
    required this.isArabic,
    required this.locale,
    required this.onTap,
  });

  final PosCart cart;
  final int discountAmount;
  final bool isArabic;
  final String locale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final discount = cart.discount;
    final String label;
    if (discount.isNone) {
      label = PosStrings.addDiscount(isArabic);
    } else if (discount.kind == PosDiscountKind.percent) {
      final percent = discount.value / 100;
      final shown = percent == percent.roundToDouble()
          ? percent.toInt().toString()
          : percent.toStringAsFixed(2);
      label = '${PosStrings.discount(isArabic)} $shown% '
          '(${posMoney(discountAmount, locale: locale)})';
    } else {
      label = '${PosStrings.discount(isArabic)} '
          '${posMoney(discountAmount, locale: locale)}';
    }

    return Material(
      color: colors.inputFill,
      borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs + 2,
          ),
          child: Row(
            children: [
              Icon(
                Icons.local_offer_outlined,
                size: 18,
                color: onTap == null
                    ? colors.textTertiary
                    : AppColors.brandPrimary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: onTap == null
                        ? colors.textTertiary
                        : colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                discount.isNone ? Icons.add_rounded : Icons.edit_outlined,
                size: 18,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.color,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final style = emphasized
        ? textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)
        : textTheme.bodyMedium?.copyWith(color: colors.textSecondary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            value,
            style: style?.copyWith(
              color: color ?? (emphasized ? colors.textPrimary : null),
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
