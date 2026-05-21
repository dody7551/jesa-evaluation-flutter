import 'package:flutter/material.dart';

import 'agent_state.dart';

// ══════════════════════════════════════════════════════════════════════════════
// DynamicChartState — per-chart-id type & color (CHANGE_CHART)
// ══════════════════════════════════════════════════════════════════════════════

/// Holds [ChartType] and accent [Color] for each logical chart id declared in
/// [ScreenContext.activeCharts] (e.g. `radarChart`, `aiReportRadarChart`,
/// `auditSummaryRadarChart`).
///
/// Widgets must call [DynamicChartScope.of] in [build] to rebuild on
/// [notifyListeners].
class DynamicChartState extends ChangeNotifier {
  final Map<String, _ChartEntry> _overrides = {};

  /// Default type when no override exists for [chartId].
  static ChartType defaultTypeFor(String chartId) {
    switch (chartId) {
      case 'radarChart':
      case 'aiReportRadarChart':
      case 'auditSummaryRadarChart':
        return ChartType.radar;
      default:
        return ChartType.none;
    }
  }

  static const Color _kDefaultColor = Color(0xFF2D7DD2);

  ChartType chartTypeFor(String chartId) =>
      _overrides[chartId]?.type ?? defaultTypeFor(chartId);

  Color chartColorFor(String chartId) =>
      _overrides[chartId]?.color ?? _kDefaultColor;

  /// `true` when the resolved type is not [ChartType.none].
  bool isRenderable(String chartId) => chartTypeFor(chartId) != ChartType.none;

  /// Applies a partial update for [chartId]. Null args keep previous values.
  void changeChartType(
    String chartId, {
    ChartType? chartType,
    Color? color,
  }) {
    final prevT = chartTypeFor(chartId);
    final prevC = _overrides[chartId]?.color ?? _kDefaultColor;
    final newT = chartType ?? prevT;
    final newC = color ?? prevC;
    _overrides[chartId] = _ChartEntry(newT, newC);
    debugPrint(
        '[DYNAMIC_CHART] changeChartType id=$chartId → type=$newT color=$newC');
    notifyListeners();
  }

  void resetChart(String chartId) {
    if (_overrides.remove(chartId) != null) {
      debugPrint('[DYNAMIC_CHART] resetChart id=$chartId');
      notifyListeners();
    }
  }
}

class _ChartEntry {
  final ChartType type;
  final Color color;
  _ChartEntry(this.type, this.color);
}

// ══════════════════════════════════════════════════════════════════════════════
// DynamicChartScope
// ══════════════════════════════════════════════════════════════════════════════

class DynamicChartScope extends InheritedNotifier<DynamicChartState> {
  const DynamicChartScope({
    super.key,
    required DynamicChartState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static DynamicChartState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<DynamicChartScope>();
    assert(
      scope?.notifier != null,
      'DynamicChartScope.of() called with no DynamicChartScope ancestor.',
    );
    return scope!.notifier!;
  }

  static DynamicChartState? maybeOf(BuildContext context) {
    return (context
            .getElementForInheritedWidgetOfExactType<DynamicChartScope>()
            ?.widget as DynamicChartScope?)
        ?.notifier;
  }
}
