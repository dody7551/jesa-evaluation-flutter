import 'package:flutter/material.dart';

// ══════════════════════════════════════════════════════════════════════════════
// DynamicUiState  (ChangeNotifier)
// ══════════════════════════════════════════════════════════════════════════════

/// Generic engine that stores arbitrary widget properties keyed by a
/// widget-identifier string (the "target").
///
/// The agent backend drives UI changes by sending a payload like:
/// ```json
/// {
///   "target": "generateReportButton",
///   "properties": {
///     "backgroundColor": "#22C55E",
///     "borderRadius": 24,
///     "text": "Analyser maintenant"
///   }
/// }
/// ```
/// The Flutter side reads these properties via [getWidgetState] and renders
/// accordingly — no new Flutter code is needed for each future customisation.
///
/// ## Supported properties (V1)
/// | Key               | Type          | Notes                       |
/// |-------------------|---------------|-----------------------------|
/// | backgroundColor   | String        | HEX (#RRGGBB) or name       |
/// | textColor         | String        | HEX (#RRGGBB) or name       |
/// | borderRadius      | num / String  | logical pixels              |
/// | visible           | bool / String | "true" / "false"            |
/// | text              | String        | label override              |
class DynamicUiState extends ChangeNotifier {
  // Internal store: widgetId → Map<propertyName, value>
  final Map<String, Map<String, dynamic>> _widgetStates = {};

  // ── Public API ────────────────────────────────────────────────────────────

  /// Merges [properties] into the state of [target].
  ///
  /// Creates the widget entry if it did not exist yet.
  /// Calls [notifyListeners] so all consumers rebuild.
  void updateWidget(String target, Map<String, dynamic> properties) {
    if (target.isEmpty) return;
    _widgetStates.putIfAbsent(target, () => {});
    _widgetStates[target]!.addAll(properties);
    debugPrint('[DynamicUiState] updateWidget "$target" → '
        '${properties.keys.toList()} applied '
        '(total keys: ${_widgetStates[target]!.length})');
    notifyListeners();
  }

  /// Returns a copy of the stored properties for [target].
  ///
  /// Returns an empty map if no properties have been set yet,
  /// so consumers can safely use fallback defaults.
  Map<String, dynamic> getWidgetState(String target) =>
      Map.unmodifiable(_widgetStates[target] ?? const {});

  /// Removes all stored properties for [target] and notifies listeners.
  void resetWidget(String target) {
    if (_widgetStates.remove(target) != null) {
      debugPrint('[DynamicUiState] resetWidget "$target"');
      notifyListeners();
    }
  }

  /// Clears all widget states.
  void resetAll() {
    if (_widgetStates.isNotEmpty) {
      _widgetStates.clear();
      debugPrint('[DynamicUiState] resetAll');
      notifyListeners();
    }
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// DynamicUiScope  (InheritedNotifier — mirrors AgentScope pattern)
// ══════════════════════════════════════════════════════════════════════════════

/// Provides [DynamicUiState] to all descendants.
///
/// Any widget that calls [DynamicUiScope.of(context)] is automatically
/// rebuilt whenever [DynamicUiState.notifyListeners()] fires.
///
/// Usage:
/// ```dart
/// DynamicUiScope(
///   notifier: _dynamicUiState,
///   child: Scaffold(...),
/// )
/// ```
class DynamicUiScope extends InheritedNotifier<DynamicUiState> {
  const DynamicUiScope({
    super.key,
    required DynamicUiState notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Reactive lookup — registers the caller as a dependent.
  /// Use inside [Widget.build] to receive automatic rebuilds.
  static DynamicUiState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<DynamicUiScope>();
    assert(scope?.notifier != null,
        'DynamicUiScope.of() called with no DynamicUiScope ancestor.');
    return scope!.notifier!;
  }

  /// Non-reactive lookup — does NOT register as a dependent.
  /// Use inside event handlers / callbacks where rebuilds are not needed.
  static DynamicUiState? maybeOf(BuildContext context) {
    return (context
            .getElementForInheritedWidgetOfExactType<DynamicUiScope>()
            ?.widget as DynamicUiScope?)
        ?.notifier;
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// UiPropertyParser  — generic property-to-Flutter-type converters
// ══════════════════════════════════════════════════════════════════════════════

/// Static helpers that convert raw JSON values to typed Flutter values.
///
/// All methods accept a nullable [value] and return a typed [fallback]
/// when the value is absent, null, or unrecognised.
abstract final class UiPropertyParser {
  // ── Color ─────────────────────────────────────────────────────────────────

  /// Parses a color from:
  /// - HEX string: `"#RRGGBB"` or `"#AARRGGBB"`
  /// - Named string: `red`, `green`, `blue`, `orange`, `purple`,
  ///   `yellow`, `black`, `white`
  /// - Falls back to [fallback] for anything else.
  static Color parseColor(dynamic value, Color fallback) {
    if (value is! String || value.isEmpty) return fallback;

    final trimmed = value.trim();

    // ── HEX ──────────────────────────────────────────────────────────────
    if (trimmed.startsWith('#')) {
      final hex = trimmed.substring(1).replaceAll(' ', '');
      try {
        if (hex.length == 6) {
          return Color(int.parse('FF$hex', radix: 16));
        }
        if (hex.length == 8) {
          return Color(int.parse(hex, radix: 16));
        }
      } catch (_) {
        return fallback;
      }
    }

    // ── Named ─────────────────────────────────────────────────────────────
    switch (trimmed.toLowerCase()) {
      case 'red':    return const Color(0xFFEF4444);
      case 'green':  return const Color(0xFF22C55E);
      case 'blue':   return const Color(0xFF2D7DD2);
      case 'orange': return const Color(0xFFE67E22);
      case 'purple': return const Color(0xFF7E57C2);
      case 'yellow': return const Color(0xFFD4AC0D);
      case 'black':  return const Color(0xFF1A2B42);
      case 'white':  return Colors.white;
    }

    return fallback;
  }

  // ── Border radius ─────────────────────────────────────────────────────────

  /// Parses a border radius from a [num] or a numeric [String].
  /// Clamps the result to the range [0, 100].
  static double parseRadius(dynamic value, double fallback) {
    double? result;
    if (value is num)    result = value.toDouble();
    if (value is String) result = double.tryParse(value);
    return (result ?? fallback).clamp(0.0, 100.0);
  }

  // ── Scale ─────────────────────────────────────────────────────────────────

  /// Uniform scale for [Transform.scale] ([num] or numeric [String]).
  static double parseScale(dynamic value, double fallback) {
    double? raw;
    if (value is num) raw = value.toDouble();
    if (value is String) raw = double.tryParse(value);
    if (raw == null) return fallback;
    return raw.clamp(0.25, 4.0);
  }

  // ── Visibility ────────────────────────────────────────────────────────────

  /// Parses visibility from:
  /// - `bool`: used directly
  /// - `String`: `"true"` / `"1"` → `true`, anything else → `false`
  static bool parseVisibility(dynamic value, bool fallback) {
    if (value is bool) return value;
    if (value is String) {
      return value.toLowerCase() == 'true' || value == '1';
    }
    return fallback;
  }

  // ── Text ──────────────────────────────────────────────────────────────────

  /// Returns [value] as a non-empty trimmed String, or [fallback].
  static String parseText(dynamic value, String fallback) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return fallback;
  }
}
