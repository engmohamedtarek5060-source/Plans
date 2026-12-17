import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/core/theme/app_spacing.dart';
import 'package:saudiaaaa/core/widgets/custom_text_field.dart';
import 'package:saudiaaaa/core/widgets/glass_surface.dart';

/// Building blocks shared by the composers (invoice, stock entry, expense
/// claim, product): numbered step cards, summary rows, a back button that can
/// be locked while saving, and a searchable picker sheet.

/// One numbered step of a composer.
class ComposerStepCard extends StatelessWidget {
  const ComposerStepCard({
    super.key,
    required this.number,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  final int number;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: AppColors.brandPrimary,
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: colors.textSecondary),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// `label ........ value` — a line of a totals block.
class ComposerSummaryRow extends StatelessWidget {
  const ComposerSummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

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
              style: TextStyle(
                color: bold ? colors.textPrimary : colors.textSecondary,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: valueColor ?? colors.textPrimary,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 16 : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The round back button at the top of a pushed screen. Pass
/// `enabled: false` while a save is in flight.
class ComposerBackButton extends StatelessWidget {
  const ComposerBackButton({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: enabled ? () => Navigator.of(context).pop() : null,
          style: IconButton.styleFrom(
            backgroundColor: context.appColors.inputFill,
          ),
        ),
      );
}

/// A searchable list in a bottom sheet; pops with the chosen item.
class SearchPickerSheet<T> extends StatefulWidget {
  const SearchPickerSheet({
    super.key,
    required this.title,
    required this.searchLabel,
    required this.items,
    required this.labelOf,
    this.subtitleOf,
    this.trailingOf,
    this.matches,
    this.emptyLabel,
  });

  final String title;
  final String searchLabel;
  final List<T> items;
  final String Function(T) labelOf;
  final String? Function(T)? subtitleOf;
  final Widget? Function(T)? trailingOf;

  /// Custom search; defaults to the label containing the query.
  final bool Function(T item, String query)? matches;
  final String? emptyLabel;

  @override
  State<SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<SearchPickerSheet<T>> {
  String _query = '';

  bool _matches(T item, String query) {
    final custom = widget.matches;
    if (custom != null) return custom(item, query);
    return widget.labelOf(item).toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items.where((i) => _matches(i, q)).toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            CustomTextField(
              label: widget.searchLabel,
              prefixIcon: Icons.search_rounded,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        widget.emptyLabel ?? '—',
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: colors.cardBorder,
                      ),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final subtitle = widget.subtitleOf?.call(item);
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          title: Text(
                            widget.labelOf(item),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: subtitle == null
                              ? null
                              : Text(
                                  subtitle,
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                  ),
                                ),
                          trailing: widget.trailingOf?.call(item),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows a [SearchPickerSheet] and returns the chosen item, or null.
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required String searchLabel,
  required List<T> items,
  required String Function(T) labelOf,
  String? Function(T)? subtitleOf,
  Widget? Function(T)? trailingOf,
  bool Function(T item, String query)? matches,
  String? emptyLabel,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SearchPickerSheet<T>(
        title: title,
        searchLabel: searchLabel,
        items: items,
        labelOf: labelOf,
        subtitleOf: subtitleOf,
        trailingOf: trailingOf,
        matches: matches,
        emptyLabel: emptyLabel,
      ),
    );

/// A floating snack bar in the app's style.
SnackBar composerSnack(String message, Color background) => SnackBar(
      content: Text(message),
      backgroundColor: background,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
    );
