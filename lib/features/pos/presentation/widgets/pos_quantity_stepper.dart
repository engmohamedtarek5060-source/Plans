import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';

/// − quantity + for a cart line. At one unit the minus becomes a delete, so a
/// line is removed the same way it is reduced.
class PosQuantityStepper extends StatelessWidget {
  const PosQuantityStepper({
    super.key,
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
    required this.isArabic,
  });

  final int quantity;
  final VoidCallback onDecrement;

  /// Null at the stock limit, which disables the plus.
  final VoidCallback? onIncrement;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final removes = quantity <= 1;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.inputFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // Minus always on the leading side, plus on the trailing side, in
        // both reading directions.
        children: [
          _StepButton(
            icon: removes ? Icons.delete_outline_rounded : Icons.remove_rounded,
            color: removes ? colors.error : colors.textPrimary,
            tooltip: removes
                ? (isArabic ? 'حذف' : 'Remove')
                : (isArabic ? 'إنقاص' : 'Decrease'),
            onTap: onDecrement,
          ),
          SizedBox(
            width: 34,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: colors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            color: onIncrement == null
                ? colors.textTertiary
                : AppColors.brandPrimary,
            tooltip: isArabic ? 'زيادة' : 'Increase',
            onTap: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }
}
