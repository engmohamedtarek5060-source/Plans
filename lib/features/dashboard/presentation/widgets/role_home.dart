import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/constants/app_strings.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/app_card.dart';
import 'package:saudiaaaa/core/widgets/empty_state.dart';
import 'package:saudiaaaa/core/widgets/screen_header.dart';
import 'package:saudiaaaa/core/widgets/section_header.dart';
import 'package:saudiaaaa/features/dashboard/presentation/widgets/quick_action_chip.dart';
import 'package:saudiaaaa/features/inventory/presentation/inventory_strings.dart';
import 'package:saudiaaaa/features/pos/presentation/pos_strings.dart';
import 'package:saudiaaaa/features/reports/presentation/reports_strings.dart';
import 'package:saudiaaaa/features/reports/presentation/screens/reports_screen.dart';
import 'package:saudiaaaa/features/shell/presentation/erp_actions.dart';

/// One shortcut on a role's Home: an (entity, action) the policy allows.
class HomeShortcut {
  const HomeShortcut({
    required this.entity,
    required this.action,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final ErpEntity entity;
  final ErpAction action;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
}

/// Home for a login that does not see company-wide figures (a storekeeper,
/// a cashier, a sales rep, an employee): their name, the actions their role
/// allows and a shortcut to each area they work in — nothing else.
class RoleHome extends ConsumerWidget {
  const RoleHome({
    super.key,
    required this.isArabic,
    required this.quickActions,
  });

  final bool isArabic;

  /// The role's write actions, already filtered by the dashboard.
  final List<HomeShortcut> quickActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final user = ref.watch(sessionUserProvider);
    final name = isArabic ? user?.fullNameAr : user?.fullName;

    final areas = [
      HomeShortcut(
        entity: ErpEntity.salesInvoice,
        action: ErpAction.list,
        icon: Icons.receipt_long_rounded,
        title: isArabic ? 'فواتير المبيعات' : 'Sales invoices',
        subtitle: isArabic
            ? 'الفواتير والعملاء وحالتها'
            : 'Invoices, customers and their status',
        color: colors.kpiRevenue,
      ),
      HomeShortcut(
        entity: ErpEntity.product,
        action: ErpAction.list,
        icon: Icons.inventory_2_rounded,
        title: AppStrings.navInventory(isArabic),
        subtitle: isArabic
            ? 'الأصناف وأرصدتها في المستودعات'
            : 'Products and their stock in each warehouse',
        color: colors.kpiBalance,
      ),
      HomeShortcut(
        entity: ErpEntity.stockMovement,
        action: ErpAction.list,
        icon: Icons.swap_vert_rounded,
        title: InventoryStrings.movements(isArabic),
        subtitle: InventoryStrings.registerSubtitle(isArabic),
        color: colors.kpiBalance,
      ),
      HomeShortcut(
        entity: ErpEntity.posSale,
        action: ErpAction.create,
        icon: Icons.point_of_sale_rounded,
        title: PosStrings.title(isArabic),
        subtitle: PosStrings.subtitle(isArabic),
        color: const Color(0xFF0EA5E9),
      ),
      HomeShortcut(
        entity: ErpEntity.expenseClaim,
        action: ErpAction.list,
        icon: Icons.request_quote_outlined,
        title: AppStrings.expensesTitle(isArabic),
        subtitle: isArabic
            ? 'مطالبات المصروفات وحالتها'
            : 'Expense claims and their status',
        color: colors.kpiExpense,
      ),
      HomeShortcut(
        entity: ErpEntity.bankAccount,
        action: ErpAction.list,
        icon: Icons.account_balance_wallet_outlined,
        title: AppStrings.navTreasury(isArabic),
        subtitle: isArabic ? 'الحسابات البنكية وحركاتها' : 'Bank accounts',
        color: AppColors.brandPrimary,
      ),
    ].where((a) => canOfferErpAction(ref, a.entity, a.action)).toList();
    final showReports = ReportsScreen.isAvailable(ref);

    void open(HomeShortcut s) => openErpAction(
          context,
          ref,
          s.entity,
          s.action,
          isArabic: isArabic,
        );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: AppSpacing.screenPadding,
      children: [
        ScreenHeader(
          title: name == null || name.trim().isEmpty
              ? AppStrings.greeting(isArabic)
              : '${AppStrings.greeting(isArabic)}${isArabic ? '،' : ','} '
                  '${name.trim()}',
          subtitle: isArabic
              ? 'مساحة عملك حسب صلاحياتك'
              : 'Your workspace, by your permissions',
        ),
        const SizedBox(height: AppSpacing.xl),
        if (quickActions.isNotEmpty) ...[
          SectionHeader(title: AppStrings.quickActions(isArabic)),
          SizedBox(
            height: 116,
            child: Row(
              children: [
                for (var i = 0; i < quickActions.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: QuickActionChip(
                      icon: quickActions[i].icon,
                      label: quickActions[i].title,
                      color: quickActions[i].color,
                      onTap: () => open(quickActions[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (areas.isNotEmpty || showReports) ...[
          SectionHeader(title: isArabic ? 'أقسامك' : 'Your areas'),
          for (final area in areas)
            _AreaTile(
              icon: area.icon,
              title: area.title,
              subtitle: area.subtitle,
              color: area.color,
              onTap: () => open(area),
            ),
          if (showReports)
            _AreaTile(
              icon: Icons.bar_chart_rounded,
              title: ReportsStrings.title(isArabic),
              subtitle: ReportsStrings.tileSubtitle(isArabic),
              color: AppColors.brandPrimary,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ReportsScreen()),
              ),
            ),
        ],
        if (quickActions.isEmpty && areas.isEmpty && !showReports)
          EmptyState(
            title: isArabic
                ? 'لا توجد أقسام متاحة لحسابك'
                : 'Nothing is open to your account yet',
            subtitle: isArabic
                ? 'اطلب من مدير النظام إضافة الصلاحيات اللي تحتاجها.'
                : 'Ask your administrator for the permissions you need.',
            icon: Icons.lock_outline_rounded,
          ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
