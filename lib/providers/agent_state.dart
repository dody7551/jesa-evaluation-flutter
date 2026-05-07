import 'package:flutter/material.dart';
import '../models/agent_action.dart';

// ══════════════════════════════════════════════════════════════════════════════
// ChartType
// ══════════════════════════════════════════════════════════════════════════════

/// All chart types the agent can request.
/// Add entries here as new chart actions are supported.
enum ChartType {
  none,
  radar,
  bar,
  line,
  pie;

  /// Parse a raw string from the agent payload (case-insensitive).
  /// Accepts both English chart names and their French equivalents.
  static ChartType fromString(String? raw) {
    switch (raw?.toUpperCase().trim()) {
      case 'RADAR':
      case 'ARAIGNEE':
      case 'ARAIGNÉE':
      case 'TOILE':        return ChartType.radar;
      case 'BAR':
      case 'BARRE':
      case 'BARRES':
      case 'HISTOGRAMME':  return ChartType.bar;
      case 'LINE':
      case 'COURBE':
      case 'LIGNE':        return ChartType.line;
      case 'PIE':
      case 'CAMEMBERT':
      case 'CIRCULAIRE':
      case 'SECTEURS':     return ChartType.pie;
      default:             return ChartType.none;
    }
  }

  String get label => switch (this) {
    ChartType.none      => 'Aucun',
    ChartType.radar     => 'Radar',
    ChartType.bar       => 'Barres',
    ChartType.line      => 'Courbe',
    ChartType.pie       => 'Camembert',
  };
}

// ══════════════════════════════════════════════════════════════════════════════
// AgentState  (ChangeNotifier)
// ══════════════════════════════════════════════════════════════════════════════

/// Reactive state managed by the agent action executor.
///
/// Consumers subscribe via [AgentScope.of(context)] and are rebuilt
/// whenever a new action changes the UI state.
class AgentState extends ChangeNotifier {
  // ── Chart state ───────────────────────────────────────────────────────────
  ChartType _chartType  = ChartType.none;
  Color     _chartColor = const Color(0xFF2D7DD2);

  // ── Last action / error ───────────────────────────────────────────────────
  AgentAction? _lastAction;
  String?      _lastError;

  // ── Getters ───────────────────────────────────────────────────────────────
  ChartType    get chartType  => _chartType;
  Color        get chartColor => _chartColor;
  AgentAction? get lastAction => _lastAction;
  String?      get lastError  => _lastError;

  bool get hasChart => _chartType != ChartType.none;

  // ── Mutations (called by action handlers) ─────────────────────────────────

  /// Update chart type and/or color. Null values are left unchanged.
  void updateChart({ChartType? chartType, Color? color}) {
    if (chartType != null) _chartType  = chartType;
    if (color     != null) _chartColor = color;
    notifyListeners();
  }

  /// Store the last successfully received action.
  void setLastAction(AgentAction action) {
    _lastAction = action;
    _lastError  = null;
    notifyListeners();
  }

  /// Store an error message (clears last action).
  void setError(String error) {
    _lastError  = error;
    notifyListeners();
  }

  /// Reset all agent-driven UI state to defaults.
  void reset() {
    _chartType  = ChartType.none;
    _chartColor = const Color(0xFF2D7DD2);
    _lastAction = null;
    _lastError  = null;
    notifyListeners();
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// AgentScope  (InheritedNotifier — consistent with ThemeScope pattern)
// ══════════════════════════════════════════════════════════════════════════════

/// Provides [AgentState] to all descendants via [InheritedNotifier].
///
/// Any widget that calls [AgentScope.of(context)] is automatically rebuilt
/// whenever [AgentState] fires [notifyListeners].
///
/// Usage:
/// ```dart
/// AgentScope(
///   notifier: _agentState,
///   child: ...,
/// )
/// ```
class AgentScope extends InheritedNotifier<AgentState> {
  const AgentScope({
    super.key,
    required AgentState notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Returns [AgentState] and subscribes the caller to future updates.
  /// Throws if no [AgentScope] is found in the tree.
  static AgentState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AgentScope>();
    assert(scope?.notifier != null,
        'AgentScope.of() called with no AgentScope ancestor.');
    return scope!.notifier!;
  }

  /// Returns [AgentState] without subscribing, or null if absent.
  /// Use in callbacks / imperative code where rebuilds are not needed.
  static AgentState? maybeOf(BuildContext context) {
    return (context
            .getElementForInheritedWidgetOfExactType<AgentScope>()
            ?.widget as AgentScope?)
        ?.notifier;
  }
}
