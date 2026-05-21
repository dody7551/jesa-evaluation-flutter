import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;

import '../models/agent_action.dart';
import '../providers/agent_state.dart';
import '../providers/dynamic_chart_state.dart';
import '../providers/dynamic_ui_state.dart';

import 'screen_context.dart';

// ══════════════════════════════════════════════════════════════════════════════
// AgentContext
// ══════════════════════════════════════════════════════════════════════════════

/// Passed to every action handler.
///
/// Contains all mutable state the handler may need.
/// Add new fields here (e.g. navigator) without changing handler signatures.
class AgentContext {
  /// Legacy agent shell (last action / errors).
  final AgentState state;

  /// Generic dynamic-UI engine (widget property overrides).
  final DynamicUiState? dynamicUiState;

  /// Per-id chart type / colour (CHANGE_CHART).
  final DynamicChartState? dynamicChartState;

  /// Resolves default chart id when payload omits `target` or sends `mainChart`.
  final ScreenContext screenContext;

  const AgentContext({
    required this.state,
    this.dynamicUiState,
    this.dynamicChartState,
    this.screenContext = const ScreenContext(screenName: 'unknown'),
  });
}

// ══════════════════════════════════════════════════════════════════════════════
// Handler typedef
// ══════════════════════════════════════════════════════════════════════════════

/// Signature for all action handlers.
///
/// [data] is the raw `data` map from [AgentAction].
/// [ctx]  provides access to reactive state and the dynamic-UI engine.
typedef AgentActionHandler = Future<void> Function(
  Map<String, dynamic> data,
  AgentContext ctx,
);

// ══════════════════════════════════════════════════════════════════════════════
// AgentExecutor  (singleton with handler registry)
// ══════════════════════════════════════════════════════════════════════════════

/// Scalable, data-driven action dispatcher.
///
/// Built-in handlers are registered automatically.
/// Add new actions by calling [register] or extending [_registerBuiltinHandlers].
///
/// ## To add a new action
/// 1. Write a top-level `_handleXxx` function below.
/// 2. Call `register('ACTION_NAME', _handleXxx)` in [_registerBuiltinHandlers].
/// 3. No changes needed anywhere else.
class AgentExecutor {
  AgentExecutor._() {
    _registerBuiltinHandlers();
  }

  /// Single shared instance.
  static final AgentExecutor instance = AgentExecutor._();

  final Map<String, AgentActionHandler> _handlers = {};

  // ── Public API ────────────────────────────────────────────────────────────

  /// Register (or replace) a handler for [action] (case-insensitive).
  void register(String action, AgentActionHandler handler) {
    final key = action.toUpperCase().trim();
    _handlers[key] = handler;
    debugPrint('[AgentExecutor] ✓ Registered: $key');
  }

  /// Dispatch [agentAction] to the matching handler.
  ///
  /// Returns `true` when a handler was found and executed.
  /// Returns `false` when [agentAction.success] is false or no handler exists.
  Future<bool> execute(AgentAction agentAction, AgentContext ctx) async {
    debugPrint('');
    debugPrint('────────── AgentExecutor.execute ──────────');
    debugPrint('[AgentExecutor] action  : ${agentAction.action}');
    debugPrint('[AgentExecutor] success : ${agentAction.success}');
    debugPrint('[AgentExecutor] data    : ${agentAction.data}');
    debugPrint('[AgentExecutor] known   : ${_handlers.keys.toList()}');

    if (!agentAction.success) {
      debugPrint('[AgentExecutor] ⚠ success=false — skipping');
      return false;
    }

    final handler = _handlers[agentAction.action];
    if (handler == null) {
      debugPrint('[AgentExecutor] ⚠ No handler for "${agentAction.action}"');
      return false;
    }

    await handler(agentAction.data, ctx);
    debugPrint('[AgentExecutor] ✓ "${agentAction.action}" executed');
    debugPrint('───────────────────────────────────────────');
    return true;
  }

  /// All currently registered action names (read-only).
  List<String> get registeredActions => List.unmodifiable(_handlers.keys);

  // ── Built-in handler registration ─────────────────────────────────────────

  void _registerBuiltinHandlers() {
    register('CHANGE_CHART',  _handleChangeChart);
    register('UPDATE_WIDGET', _handleUpdateWidget);
    // ↑ Add future built-in handlers here.
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Built-in handler: CHANGE_CHART
// ══════════════════════════════════════════════════════════════════════════════
//
// Payload shape:
//   {
//     "target":    "radarChart" | "aiReportRadarChart" | "auditSummaryRadarChart" | …
//     "chartType": "RADAR" | "BAR" | "LINE" | "PIE",
//     "color":     "GREEN" | "#22C55E" | …            // optional
//   }
//
// Both chartType and color are optional — omitting one preserves current value.

Future<void> _handleChangeChart(
  Map<String, dynamic> data,
  AgentContext ctx,
) async {
  final explicit     = (data['target']    as String?)?.trim();
  final chartTypeRaw = data['chartType']  as String?;
  final colorRaw     = data['color']      as String?;

  if (ctx.screenContext.activeCharts.isEmpty) {
    debugPrint('[DYNAMIC_CHART] no active chart available — ignored');
    return;
  }

  final resolvedId = _resolveChartTarget(explicit, ctx.screenContext);

  if (!ctx.screenContext.activeCharts.contains(resolvedId)) {
    debugPrint(
      '[DYNAMIC_CHART] target "$resolvedId" not in activeCharts '
      '${ctx.screenContext.activeCharts} — ignored',
    );
    return;
  }

  debugPrint('');
  debugPrint('[DYNAMIC_CHART] changing '
      '${explicit ?? "(no target)"} → resolved="$resolvedId" '
      '| chartType=${chartTypeRaw ?? '(unchanged)'}');

  if (ctx.dynamicChartState == null) {
    debugPrint('[DYNAMIC_CHART] ⚠ DynamicChartState not available');
    return;
  }

  final chartEngine = ctx.dynamicChartState!;
  final chartType = ChartType.fromString(chartTypeRaw);

  if (chartType == ChartType.none && chartTypeRaw != null) {
    debugPrint('[DYNAMIC_CHART] ⚠ Unrecognised chartType "$chartTypeRaw" — '
        'keeping current type');
  }

  final Color? resolvedColor =
      colorRaw == null ? null : _parseChartColor(colorRaw, chartEngine, resolvedId);

  chartEngine.changeChartType(
    resolvedId,
    chartType: chartType != ChartType.none ? chartType : null,
    color:     resolvedColor,
  );
}

/// Maps legacy `mainChart` / omitted target onto [ScreenContext.activeCharts].
///
/// Preconditions: [ScreenContext.activeCharts] must not be empty — the
/// [CHANGE_CHART] handler returns early when it is.
String _resolveChartTarget(String? explicit, ScreenContext ctx) {
  final raw = explicit?.trim();
  if (raw != null &&
      raw.isNotEmpty &&
      raw.toLowerCase() != 'mainchart') {
    return raw;
  }
  return ctx.activeCharts.first;
}

Color _parseChartColor(
  String raw,
  DynamicChartState engine,
  String chartId,
) {
  final fallback = engine.chartColorFor(chartId);
  switch (raw.toUpperCase().trim()) {
    case 'GREEN':  return const Color(0xFF3DAA6D);
    case 'RED':    return const Color(0xFFD95F5F);
    case 'BLUE':   return const Color(0xFF2D7DD2);
    case 'ORANGE': return const Color(0xFFE67E22);
    case 'PURPLE': return const Color(0xFF7E57C2);
    case 'YELLOW': return const Color(0xFFD4AC0D);
    case 'CYAN':   return const Color(0xFF2D8EBF);
    default:
      if (raw.startsWith('#')) {
        try {
          final hex = raw.substring(1).replaceAll(' ', '');
          if (hex.length == 6) {
            return Color(int.parse('FF$hex', radix: 16));
          }
          if (hex.length == 8) return Color(int.parse(hex, radix: 16));
        } catch (_) {
          /* fall-through */
        }
      }
      return fallback;
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Built-in handler: UPDATE_WIDGET  (generic dynamic-UI engine)
// ══════════════════════════════════════════════════════════════════════════════
//
// Payload shape:
//   {
//     "target":     "generateReportButton",   // widget identifier
//     "properties": {                          // arbitrary key-value pairs
//       "backgroundColor": "#22C55E",
//       "borderRadius": 24,
//       "text": "Analyser maintenant",
//       "visible": true,
//       "textColor": "white"
//     }
//   }
//
// Adding support for a new widget: zero Flutter code required.
// The target widget reads its properties via DynamicUiScope.of(context).getWidgetState(id).

Future<void> _handleUpdateWidget(
  Map<String, dynamic> data,
  AgentContext ctx,
) async {
  final target     = (data['target']     as String?)?.trim();
  final properties = data['properties']  as Map<String, dynamic>?;

  if (target == null || target.isEmpty) {
    debugPrint('[UPDATE_WIDGET] ⚠ Missing "target" in payload');
    return;
  }
  if (properties == null || properties.isEmpty) {
    debugPrint('[UPDATE_WIDGET] ⚠ Missing or empty "properties" in payload');
    return;
  }
  if (ctx.dynamicUiState == null) {
    debugPrint('[UPDATE_WIDGET] ⚠ DynamicUiState not available in context');
    return;
  }

  debugPrint('[UPDATE_WIDGET] target=$target  props=${properties.keys.toList()}');
  ctx.dynamicUiState!.updateWidget(target, properties);
}

