import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/utils/number_input.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';

/// Sets the sale discount as an amount or a percentage.
///
/// Pops the new [PosDiscount] (`PosDiscount.none()` to remove it), or null
/// when cancelled.
class PosDiscountDialog extends StatefulWidget {
  const PosDiscountDialog({
    super.key,
    required this.initial,
    required this.subtotal,
    required this.isArabic,
  });

  final PosDiscount initial;

  /// The cart value in halalas, the ceiling for an amount.
  final int subtotal;
  final bool isArabic;

  static Future<PosDiscount?> show(
    BuildContext context, {
    required PosDiscount initial,
    required int subtotal,
    required bool isArabic,
  }) =>
      showDialog<PosDiscount>(
        context: context,
        builder: (_) => PosDiscountDialog(
          initial: initial,
          subtotal: subtotal,
          isArabic: isArabic,
        ),
      );

  @override
  State<PosDiscountDialog> createState() => _PosDiscountDialogState();
}

class _PosDiscountDialogState extends State<PosDiscountDialog> {
  late PosDiscountKind _kind =
      widget.initial.isNone ? PosDiscountKind.amount : widget.initial.kind;
  late final TextEditingController _value =
      TextEditingController(text: _initialText(widget.initial));
  String? _error;

  static String _initialText(PosDiscount discount) {
    if (discount.isNone) return '';
    if (discount.kind == PosDiscountKind.amount) {
      return fromHalalas(discount.value).toStringAsFixed(2);
    }
    // 1250 bp → "12.5", 1000 bp → "10".
    final percent = discount.value / 100;
    return percent == percent.roundToDouble()
        ? percent.toInt().toString()
        : percent.toString();
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _apply() {
    final isArabic = widget.isArabic;
    final parsed = parseAmountInput(_value.text);
    if (parsed == null || parsed <= 0) {
      setState(() => _error = PosStrings.discountInvalid(isArabic));
      return;
    }

    final PosDiscount discount;
    if (_kind == PosDiscountKind.percent) {
      final basisPoints = (parsed * 100).round();
      if (basisPoints > kFullBasisPoints) {
        setState(() => _error = PosStrings.discountOverPercent(isArabic));
        return;
      }
      discount = PosDiscount.percent(basisPoints);
    } else {
      final halalas = toHalalas(parsed);
      if (halalas > widget.subtotal) {
        setState(() => _error = PosStrings.discountOverSubtotal(isArabic));
        return;
      }
      discount = PosDiscount.amount(halalas);
    }
    Navigator.of(context).pop(discount);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;

    return AlertDialog(
      title: Text(PosStrings.discountTitle(isArabic)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<PosDiscountKind>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: PosDiscountKind.amount,
                label: Text(PosStrings.discountAmount(isArabic)),
              ),
              ButtonSegment(
                value: PosDiscountKind.percent,
                label: Text(PosStrings.discountPercent(isArabic)),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (selection) => setState(() {
              _kind = selection.first;
              _error = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _apply(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: PosStrings.discountValue(isArabic),
              suffixText: _kind == PosDiscountKind.percent
                  ? '%'
                  : (isArabic ? 'ر.س' : 'SAR'),
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        if (!widget.initial.isNone)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const PosDiscount.none()),
            child: Text(PosStrings.removeDiscount(isArabic)),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppStrings.cancel(isArabic)),
        ),
        FilledButton(
          onPressed: _apply,
          child: Text(PosStrings.apply(isArabic)),
        ),
      ],
    );
  }
}
