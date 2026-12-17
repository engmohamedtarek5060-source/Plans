import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';

/// The login screen's sample-role picker in local mode: one tap signs in as
/// that role, to try what each one may and may not do.
///
/// Collapsed by default — signing in with a Gmail address is the main path —
/// and opened with a tap on its header.
class DemoAccountsPanel extends StatefulWidget {
  const DemoAccountsPanel({
    super.key,
    required this.isArabic,
    required this.enabled,
    required this.onPick,
  });

  final bool isArabic;
  final bool enabled;
  final ValueChanged<DemoAccount> onPick;

  @override
  State<DemoAccountsPanel> createState() => _DemoAccountsPanelState();
}

class _DemoAccountsPanelState extends State<DemoAccountsPanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isArabic = widget.isArabic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                const Icon(
                  Icons.science_outlined,
                  size: 18,
                  color: AppColors.brandWarning,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'أو جرّب صلاحيات دور معيّن'
                        : 'Or try a specific role',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_expanded
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isArabic
                          ? 'حسابات شركة نموذجية جوه التطبيق بس، مش على '
                              'السيرفر. باسورد كل الحسابات: '
                              '$kDemoAccountPassword'
                          : 'Sample-company accounts inside the app only, '
                              'not on the server. Every account\'s password: '
                              '$kDemoAccountPassword',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final account in kDemoAccounts) ...[
                      _AccountTile(
                        account: account,
                        isArabic: isArabic,
                        enabled: widget.enabled,
                        onTap: () => widget.onPick(account),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.account,
    required this.isArabic,
    required this.enabled,
    required this.onTap,
  });

  final DemoAccount account;
  final bool isArabic;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.account_circle_outlined,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.title(isArabic),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      account.email,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      account.whatToTry(isArabic),
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.login_rounded,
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
