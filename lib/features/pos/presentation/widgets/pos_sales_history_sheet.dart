import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/providers/locale_provider.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/utils/error_message.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/error_state.dart';
import 'package:saudiaaaa/core/widgets/skeleton_loader.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_providers.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_format.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/screens/pos_receipt_screen.dart';

/// Today's receipts; tap one to reopen it.
class PosSalesHistorySheet extends ConsumerWidget {
  const PosSalesHistorySheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => const FractionallySizedBox(
          heightFactor: 0.8,
          child: PosSalesHistorySheet(),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = ref.watch(localeProvider.notifier).isArabic;
    final locale = isArabic ? 'ar' : 'en';
    final colors = context.appColors;
    final sales = ref.watch(posTodaySalesProvider);
    final summary = sales.whenOrNull(data: PosDaySummary.of);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  PosStrings.todaySales(isArabic),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              if (summary != null)
                Text(
                  PosStrings.todaySummary(
                    isArabic,
                    summary.count,
                    posMoney(summary.total, locale: locale),
                  ),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: sales.when(
              loading: () => const SingleChildScrollView(
                child: ListSkeleton(itemCount: 5),
              ),
              error: (error, _) => ErrorState(
                message: describeError(error, isArabic),
                retryLabel: AppStrings.retry(isArabic),
                onRetry: () => ref.invalidate(posTodaySalesProvider),
              ),
              data: (receipts) => receipts.isEmpty
                  ? EmptyState(
                      title: PosStrings.noSalesToday(isArabic),
                      subtitle: PosStrings.noSalesTodaySubtitle(isArabic),
                      icon: Icons.receipt_long_outlined,
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.refresh(posTodaySalesProvider.future),
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        itemCount: receipts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) => _ReceiptTile(
                          receipt: receipts[index],
                          isArabic: isArabic,
                          locale: locale,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({
    required this.receipt,
    required this.isArabic,
    required this.locale,
  });

  final PosReceipt receipt;
  final bool isArabic;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isCash = receipt.method == PosPaymentMethod.cash;

    return AppCard(
      elevated: false,
      padding: const EdgeInsets.all(AppSpacing.sm),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PosReceiptScreen(receipt: receipt),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.brandPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isCash ? Icons.payments_outlined : Icons.credit_card_rounded,
              color: AppColors.brandPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  receipt.number,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${posTime(receipt.date)} · ${receipt.method.label(isArabic)}'
                  ' · ${PosStrings.items(isArabic, receipt.itemCount)}',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            posMoney(receipt.total, locale: locale),
            style: TextStyle(
              color: colors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
