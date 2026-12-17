/// Permission keys are compared in one canonical form: `resource:action`,
/// lower-case, kebab-case resource.
library;

/// `SALES_INVOICES.CREATE`, `sales-invoices.create`, `sales_invoices:create`
/// → `sales-invoices:create`. The last `.` or `:` splits resource from action.
String normalizePermissionKey(String raw) {
  final trimmed = raw.trim().toLowerCase();
  if (trimmed.isEmpty) return '';
  if (trimmed == '*') return '*:*';

  final split = trimmed.lastIndexOf(RegExp('[:.]'));
  if (split <= 0 || split == trimmed.length - 1) {
    return trimmed.replaceAll('_', '-');
  }
  final resource =
      trimmed.substring(0, split).replaceAll('_', '-').replaceAll('.', '-');
  final action = trimmed.substring(split + 1).replaceAll('_', '-');
  return '$resource:$action';
}
