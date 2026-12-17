import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_effects.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/number_input.dart';
import 'package:saudiaaaa/core/widgets/app_chip.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_format.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/widgets/pos_cart_panel.dart';

/// Takes the payment for the cart. Pops the receipt once the sale is booked.
class PosCheckoutSheet extends ConsumerStatefulWidget {
  const PosCheckoutSheet({super.key});

  static Future<PosReceipt?> show(BuildContext context) =>
      showModalBottomSheet<PosReceipt>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => const PosCheckoutSheet(),
      );

  @override
  ConsumerState<PosCheckoutSheet> createState() => _PosCheckoutSheetState();
}

class _PosCheckoutSheetState extends ConsumerState<PosCheckoutSheet> {
  PosPaymentMethod _method = PosPaymentMethod.cash;
  final _tendered = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Exact cash is the most common case: one tap to confirm.
    final total = ref.read(posControllerProvider).cart.totals.total;
    _tendered.text = _format(total);
  }

  @override
  void dispose() {
    _tendered.dispose();
    super.dispose();
  }

  static String _format(int halalas) => fromHalalas(halalas).toStringAsFixed(2);

  int get _tenderedHalalas => toHalalas(parseAmountInput(_tendered.text) ?? 0);

  PosPayment get _payment => _method == PosPaymentMethod.cash
      ? PosPayment.cash(_tenderedHalalas)
      : const PosPayment.card();

  Future<void> _pay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final receipt =
        await ref.read(posControllerProvider.notifier).checkout(_payment);
    if (!mounted || receipt == null) return;
    unawaited(HapticFeedback.mediumImpact());
    Navigator.of(context).pop(receipt);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final state = ref.watch(posControllerProvider);
    final total = state.cart.totals.total;
    final payment = _payment;
    final problem =
        PosSaleRequest(cart: state.cart, payment: payment).problem;
    final busy = state.isCheckingOut;
    final shortBy = _method == PosPaymentMethod.cash && _tenderedHalalas < total
        ? total - _tenderedHalalas
        : 0;

    return PopScope(
      // Not while the payment is going through.
      canPop: !busy,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                PosStrings.checkoutTitle(isArabic),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  boxShadow: AppEffects.glowShadow(
                    AppColors.brandPrimary,
                    blur: 18,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      PosStrings.amountDue(isArabic),
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        posMoney(total, locale: locale),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  for (final method in PosPaymentMethod.values) ...[
                    if (method != PosPaymentMethod.values.first)
                      const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _MethodOption(
                        method: method,
                        isArabic: isArabic,
                        selected: _method == method,
                        onTap: busy
                            ? null
                            : () => setState(() => _method = method),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_method == PosPaymentMethod.cash) ...[
                TextField(
                  controller: _tendered,
                  enabled: !busy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (problem == null && !busy) unawaited(_pay());
                  },
                  decoration: InputDecoration(
                    labelText: PosStrings.cashReceived(isArabic),
                    prefixIcon: const Icon(Icons.payments_outlined),
                    suffixText: isArabic ? 'ر.س' : 'SAR',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final amount in suggestedTenders(total))
                      AppChip(
                        label: amount == total
                            ? PosStrings.exact(isArabic)
                            : posMoney(amount, locale: locale),
                        isSelected: _tenderedHalalas == amount,
                        onTap: () {
                          if (busy) return;
                          setState(() => _tendered.text = _format(amount));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _ChangeLine(
                  label: shortBy > 0
                      ? PosStrings.shortBy(isArabic)
                      : PosStrings.change(isArabic),
                  value: posMoney(
                    shortBy > 0 ? shortBy : payment.changeFor(total),
                    locale: locale,
                  ),
                  color: shortBy > 0 ? colors.error : colors.success,
                ),
              ] else
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        PosStrings.cardHint(isArabic),
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    ),
                  ],
                ),
              if (state.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                PosNotice(message: describePosError(state.error!, isArabic)),
              ],
              const SizedBox(height: AppSpacing.lg),
              CustomPrimaryButton(
                label: PosStrings.confirmPayment(isArabic),
                icon: Icons.check_circle_outline_rounded,
                isLoading: busy,
                useGradient: true,
                size: ButtonSize.lg,
                onPressed: problem == null && !busy ? _pay : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MethodOption extends StatelessWidget {
  const _MethodOption({
    required this.method,
    required this.isArabic,
    required this.selected,
    required this.onTap,
  });

  final PosPaymentMethod method;
  final bool isArabic;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final accent = selected ? AppColors.brandPrimary : colors.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          child: AnimatedContainer(
            duration: AppEffects.fast,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.brandPrimary.withValues(alpha: 0.1)
                  : colors.inputFill,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: Border.all(
                color: selected ? AppColors.brandPrimary : colors.cardBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  method == PosPaymentMethod.cash
                      ? Icons.payments_rounded
                      : Icons.credit_card_rounded,
                  color: accent,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  method.label(isArabic),
                  style: TextStyle(
                    color: selected ? colors.textPrimary : colors.textSecondary,
                    fontWeight: FontWeight.w700,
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

class _ChangeLine extends StatelessWidget {
  const _ChangeLine({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ],
      ),
    );
  }
}
