import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/premium_background.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_format.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

/// A sale's receipt — right after checkout ([justCompleted]) or reopened from
/// today's sales.
class PosReceiptScreen extends ConsumerWidget {
  const PosReceiptScreen({
    super.key,
    required this.receipt,
    this.justCompleted = false,
  });

  final PosReceipt receipt;
  final bool justCompleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final company = ref.watch(sessionUserProvider)?.company?.name;
    final invoiceId = receipt.invoiceId;
    final canOpenInvoice = invoiceId != null &&
        canOfferErpAction(ref, ErpEntity.salesInvoice, ErpAction.view);

    Future<void> copy() async {
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(
        ClipboardData(
          text: receiptAsText(
            receipt,
            isArabic: isArabic,
            locale: locale,
            company: company,
          ),
        ),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(PosStrings.receiptCopied(isArabic)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: AppSpacing.screenPadding,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                  if (justCompleted) ...[
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: colors.success.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 40,
                          color: colors.success,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      PosStrings.saleCompleted(isArabic),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (receipt.change > 0) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${PosStrings.change(isArabic)}: '
                        '${posMoney(receipt.change, locale: locale)}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.success,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  _ReceiptCard(
                    receipt: receipt,
                    company: company,
                    isArabic: isArabic,
                    locale: locale,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (justCompleted) ...[
                    CustomPrimaryButton(
                      label: PosStrings.newSale(isArabic),
                      icon: Icons.add_shopping_cart_rounded,
                      useGradient: true,
                      size: ButtonSize.lg,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: CustomPrimaryButton(
                          label: PosStrings.copyReceipt(isArabic),
                          icon: Icons.copy_rounded,
                          variant: ButtonVariant.secondary,
                          onPressed: copy,
                        ),
                      ),
                      if (canOpenInvoice) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: CustomPrimaryButton(
                            label: PosStrings.openInvoice(isArabic),
                            icon: Icons.receipt_long_outlined,
                            variant: ButtonVariant.ghost,
                            onPressed: () => openErpAction(
                              context,
                              ref,
                              ErpEntity.salesInvoice,
                              ErpAction.view,
                              id: invoiceId,
                              isArabic: isArabic,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.receipt,
    required this.company,
    required this.isArabic,
    required this.locale,
  });

  final PosReceipt receipt;
  final String? company;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final invoiceNumber = receipt.invoiceNumber;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (company != null && company!.trim().isNotEmpty)
            Text(
              company!,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          Text(
            PosStrings.simplifiedTaxInvoice(isArabic),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const _Rule(),
          _InfoRow(
            label: PosStrings.receiptNo(isArabic),
            value: receipt.number,
            ltr: true,
          ),
          if (invoiceNumber != null)
            _InfoRow(
              label: PosStrings.invoiceNo(isArabic),
              value: invoiceNumber,
              ltr: true,
            ),
          _InfoRow(
            label: PosStrings.dateTime(isArabic),
            value: posTimestamp(receipt.date),
            ltr: true,
          ),
          if (receipt.cashierName.isNotEmpty)
            _InfoRow(
              label: PosStrings.cashier(isArabic),
              value: receipt.cashierName,
            ),
          _InfoRow(
            label: PosStrings.paymentMethod(isArabic),
            value: receipt.method.label(isArabic),
          ),
          const _Rule(),
          for (final line in receipt.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.label(isArabic),
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${line.quantity} × '
                          '${posMoney(line.unitPrice, locale: locale)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    posMoney(line.unitPrice * line.quantity, locale: locale),
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          const _Rule(),
          _InfoRow(
            label: PosStrings.subtotal(isArabic),
            value: posMoney(receipt.subtotal, locale: locale),
          ),
          if (receipt.discount > 0)
            _InfoRow(
              label: PosStrings.discount(isArabic),
              value: '− ${posMoney(receipt.discount, locale: locale)}',
              color: colors.success,
            ),
          _InfoRow(
            label: PosStrings.vat(isArabic),
            value: posMoney(receipt.vat, locale: locale),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: [
              Expanded(
                child: Text(
                  PosStrings.total(isArabic),
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                posMoney(receipt.total, locale: locale),
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          _InfoRow(
            label: PosStrings.paid(isArabic),
            value: posMoney(receipt.tendered, locale: locale),
          ),
          if (receipt.change > 0)
            _InfoRow(
              label: PosStrings.change(isArabic),
              value: posMoney(receipt.change, locale: locale),
            ),
          const _Rule(),
          Text(
            PosStrings.thankYou(isArabic),
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.color,
    this.ltr = false,
  });

  final String label;
  final String value;
  final Color? color;

  /// Codes and timestamps read left to right in both languages.
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: colors.textSecondary, fontSize: 13),
            ),
          ),
          Text(
            value,
            textDirection: ltr ? TextDirection.ltr : null,
            style: TextStyle(
              color: color ?? colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// The dashed rule between a receipt's sections.
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.cardBorder;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const dash = 6.0;
          const gap = 4.0;
          final count = (constraints.maxWidth / (dash + gap)).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < count; i++)
                SizedBox(
                  width: dash,
                  height: 1,
                  child: ColoredBox(color: color),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The receipt as plain text, for the clipboard (and from there a chat, an
/// email or a printer app).
String receiptAsText(
  PosReceipt receipt, {
  required bool isArabic,
  required String locale,
  String? company,
}) {
  final buffer = StringBuffer();
  if (company != null && company.trim().isNotEmpty) buffer.writeln(company);
  buffer
    ..writeln(PosStrings.simplifiedTaxInvoice(isArabic))
    ..writeln('${PosStrings.receiptNo(isArabic)}: ${receipt.number}');
  final invoiceNumber = receipt.invoiceNumber;
  if (invoiceNumber != null) {
    buffer.writeln('${PosStrings.invoiceNo(isArabic)}: $invoiceNumber');
  }
  buffer
    ..writeln('${PosStrings.dateTime(isArabic)}: ${posTimestamp(receipt.date)}')
    ..writeln('--------------------------------');
  for (final line in receipt.lines) {
    buffer.writeln(
      '${line.label(isArabic)}  ${line.quantity} × '
      '${posMoney(line.unitPrice, locale: locale)} = '
      '${posMoney(line.unitPrice * line.quantity, locale: locale)}',
    );
  }
  buffer
    ..writeln('--------------------------------')
    ..writeln(
      '${PosStrings.subtotal(isArabic)}: '
      '${posMoney(receipt.subtotal, locale: locale)}',
    );
  if (receipt.discount > 0) {
    buffer.writeln(
      '${PosStrings.discount(isArabic)}: '
      '-${posMoney(receipt.discount, locale: locale)}',
    );
  }
  buffer
    ..writeln(
      '${PosStrings.vat(isArabic)}: ${posMoney(receipt.vat, locale: locale)}',
    )
    ..writeln(
      '${PosStrings.total(isArabic)}: '
      '${posMoney(receipt.total, locale: locale)}',
    )
    ..writeln(
      '${PosStrings.paymentMethod(isArabic)}: ${receipt.method.label(isArabic)}',
    );
  if (receipt.change > 0) {
    buffer.writeln(
      '${PosStrings.change(isArabic)}: '
      '${posMoney(receipt.change, locale: locale)}',
    );
  }
  return buffer.toString().trimRight();
}
