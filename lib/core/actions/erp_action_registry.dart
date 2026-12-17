import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';

/// Where an action leads: a screen to push, or a main-shell tab.
sealed class ErpActionTarget {
  const ErpActionTarget();
}

/// Pushes a Composer / list / detail screen. [id] is the record id for VIEW
/// and EDIT, null otherwise.
final class ScreenTarget extends ErpActionTarget {
  const ScreenTarget(this.builder);
  final Widget Function(BuildContext context, int? id) builder;
}

/// Switches the main shell to a tab (for lists that live in the shell).
final class ShellTabTarget extends ErpActionTarget {
  const ShellTabTarget(this.tabIndex, this.select);
  final int tabIndex;
  final void Function(WidgetRef ref, int index) select;
}

/// The approved registry (p.18): the only screens an action — whether coded
/// in the app or sent by the server — may open.
///
/// Rules enforced here (p.19 step 3, p.5 "Operational Action Repair"):
///  * a key resolves to exactly the Composer registered for it;
///  * `CREATE` is **never** resolved to a list to paper over a missing
///    screen — an unregistered action resolves to null and the caller says
///    "not available yet";
///  * the server can only pick among registered composers; it never ships
///    code.
class ErpActionRegistry {
  ErpActionRegistry(Map<String, ErpActionTarget> targets)
      : _targets = Map.unmodifiable(targets);

  final Map<String, ErpActionTarget> _targets;

  static String keyFor(ErpEntity entity, ErpAction action) =>
      '${entity.key}:${action.key}';

  ErpActionTarget? resolve(ErpEntity entity, ErpAction action) =>
      _targets[keyFor(entity, action)];

  bool supports(ErpEntity entity, ErpAction action) =>
      _targets.containsKey(keyFor(entity, action));

  /// Every registered key — the basis of the PASSED/FAILED/BLOCKED report.
  Iterable<String> get keys => _targets.keys;
}

/// Overridden at the shell with the concrete registry.
final erpActionRegistryProvider = Provider<ErpActionRegistry>(
  (ref) => ErpActionRegistry(const {}),
);

/// A server-driven action descriptor (P2, p.18):
/// `{code:"CREATE", entity:"sales-invoices", composer:"sales-invoices:create",
///   visible:true, label:"…", labelAr:"…"}`.
///
/// The backend may show/hide an existing button or relabel it. A descriptor
/// whose composer is not in the approved registry is dropped — a new screen
/// needs a new app release.
class ServerActionDescriptor {
  const ServerActionDescriptor({
    required this.entity,
    required this.action,
    required this.visible,
    this.label,
    this.labelAr,
  });

  final ErpEntity entity;
  final ErpAction action;
  final bool visible;
  final String? label;
  final String? labelAr;

  /// Parses a descriptor, or null when it names an unknown entity/action or a
  /// composer that differs from the one registered for its key.
  static ServerActionDescriptor? tryParse(
    Map<String, dynamic> json,
    ErpActionRegistry registry,
  ) {
    final action = ErpAction.fromCode(asStringOrNull(json['code']));
    final entityKey = asStringOrNull(json['entity'])?.trim().toLowerCase();
    ErpEntity? entity;
    for (final e in ErpEntity.values) {
      if (e.key == entityKey) entity = e;
    }
    if (action == null || entity == null) return null;

    final composer = asStringOrNull(json['composer'])?.trim().toLowerCase();
    final expected = ErpActionRegistry.keyFor(entity, action);
    if (composer != null && composer != expected) return null;
    if (!registry.supports(entity, action)) return null;

    return ServerActionDescriptor(
      entity: entity,
      action: action,
      visible: asBool(json['visible'], fallback: true),
      label: asStringOrNull(json['label']),
      labelAr: asStringOrNull(json['labelAr']),
    );
  }
}
