import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/custom_primary_button.dart';
import 'package:saudiaaaa/core/widgets/status_badge.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/invoice_actions_controller.dart';
import 'package:saudiaaaa/features/sales/presentation/screens/invoice_composer_screen.dart';

/// The invoice's available actions, decided by the [AccessPolicy] for this
/// user, this document state, this author and this branch (the four axes of
/// p.2: who / when / where / how).
///
/// A button that isn't permitted isn't shown. The server re-checks every
/// action; its 403 (or validation) message is shown as-is.
class InvoiceActionBar extends ConsumerWidget {
  const InvoiceActionBar({
    super.key,
    required this.detail,
    required this.isArabic,
  });

  final InvoiceDetail detail;
  final bool isArabic;

  /// In the order they read best on the bar.
  static const _order = [
    ErpAction.submit,
    ErpAction.approve,
    ErpAction.post,
    ErpAction.reject,
    ErpAction.reverse,
    ErpAction.edit,
    ErpAction.cancel,
    ErpAction.delete,
  ];

  AccessRequest _request(ErpAction action) => AccessRequest(
        ErpEntity.salesInvoice,
        action,
        state: detail.documentState,
        createdByUserId: detail.createdByUserId,
        submittedByUserId: detail.submittedByUserId,
        branchId: detail.branchId,
        amount: detail.total,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(accessPolicyProvider);
    final running = ref.watch(invoiceActionsProvider(detail.rawId));
    final colors = context.appColors;

    final available = <(ErpAction, AccessDecision)>[
      for (final action in _order)
        if (policy.can(_request(action)) case final d when d.isPermitted)
          (action, d),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  isArabic ? 'حالة المستند:' : 'Document state:',
                  style: TextStyle(color: colors.textSecondary),
                ),
                const SizedBox(width: AppSpacing.xs),
                StatusBadge(
                  label: detail.documentState.label(isArabic),
                  color: AppColors.brandPrimary,
                ),
              ],
            ),
            if (available.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final (action, decision) in available)
                    CustomPrimaryButton(
                      label: action.label(isArabic),
                      icon: _icon(action),
                      isExpanded: false,
                      size: ButtonSize.sm,
                      variant: _variant(action),
                      isLoading: running == action,
                      onPressed: running != null
                          ? null
                          : () => _onAction(context, ref, action, decision),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    ErpAction action,
    AccessDecision decision,
  ) async {
    if (action == ErpAction.edit) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InvoiceComposerScreen(invoiceId: detail.rawId),
        ),
      );
      return;
    }

    final needsReason =
        action == ErpAction.reject || action == ErpAction.reverse;
    final confirmed = await showDialog<_Confirmation>(
      context: context,
      builder: (_) => _ConfirmDialog(
        isArabic: isArabic,
        action: action,
        number: detail.number,
        needsReason: needsReason,
        note: decision.needsConfirmation ? decision.reason(isArabic) : null,
      ),
    );
    if (confirmed == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final colors = context.appColors;

    final error = await ref
        .read(invoiceActionsProvider(detail.rawId).notifier)
        .run(action, reason: confirmed.reason);

    if (error != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(error.localizedMessage(isArabic)),
          backgroundColor: colors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(_doneMessage(action)),
        backgroundColor: colors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (action == ErpAction.delete) {
      unawaited(navigator.maybePop());
    }
  }

  String _doneMessage(ErpAction action) => switch (action) {
        ErpAction.submit =>
          isArabic ? 'تم تقديم الفاتورة للاعتماد.' : 'Submitted for approval.',
        ErpAction.approve => isArabic ? 'تم اعتماد الفاتورة.' : 'Approved.',
        ErpAction.reject => isArabic ? 'تم رفض الفاتورة.' : 'Rejected.',
        ErpAction.post => isArabic ? 'تم ترحيل الفاتورة.' : 'Posted.',
        ErpAction.reverse => isArabic
            ? 'تم إنشاء قيد عكسي مرتبط بالفاتورة.'
            : 'A linked reversal was created.',
        ErpAction.cancel => isArabic ? 'تم إلغاء الفاتورة.' : 'Cancelled.',
        ErpAction.delete => isArabic ? 'تم حذف المسودة.' : 'Draft deleted.',
        _ => isArabic ? 'تم.' : 'Done.',
      };

  static IconData _icon(ErpAction action) => switch (action) {
        ErpAction.submit => Icons.send_rounded,
        ErpAction.approve => Icons.verified_outlined,
        ErpAction.reject => Icons.block_rounded,
        ErpAction.post => Icons.account_balance_outlined,
        ErpAction.reverse => Icons.undo_rounded,
        ErpAction.edit => Icons.edit_outlined,
        ErpAction.cancel => Icons.cancel_outlined,
        ErpAction.delete => Icons.delete_outline_rounded,
        _ => Icons.play_arrow_rounded,
      };

  static ButtonVariant _variant(ErpAction action) => switch (action) {
        ErpAction.approve || ErpAction.post => ButtonVariant.primary,
        ErpAction.reject ||
        ErpAction.reverse ||
        ErpAction.delete =>
          ButtonVariant.danger,
        _ => ButtonVariant.secondary,
      };
}

class _Confirmation {
  const _Confirmation(this.reason);
  final String? reason;
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.isArabic,
    required this.action,
    required this.number,
    required this.needsReason,
    this.note,
  });

  final bool isArabic;
  final ErpAction action;
  final String number;
  final bool needsReason;
  final String? note;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _reasonOk => !widget.needsReason || _reason.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final label = widget.action.label(isArabic);
    final note = widget.note;

    return AlertDialog(
      title: Text('$label — ${widget.number}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isArabic
                ? 'هل تريد تنفيذ «$label» على هذه الفاتورة؟'
                : 'Do you want to $label this invoice?',
          ),
          if (widget.action == ErpAction.post) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              isArabic
                  ? 'الترحيل ينشئ أثرًا محاسبيًا ولا يمكن تعديل الفاتورة بعده؛ التصحيح يكون بالعكس.'
                  : 'Posting creates the accounting entry; the invoice can no '
                      'longer be edited — corrections are made by reversal.',
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(note, style: TextStyle(color: context.appColors.warning)),
          ],
          if (widget.needsReason) ...[
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 2,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: isArabic ? 'السبب (إلزامي)' : 'Reason (required)',
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(isArabic ? 'تراجع' : 'Back'),
        ),
        FilledButton(
          onPressed: _reasonOk
              ? () => Navigator.of(context).pop(
                    _Confirmation(
                      widget.needsReason ? _reason.text.trim() : null,
                    ),
                  )
              : null,
          child: Text(label),
        ),
      ],
    );
  }
}
