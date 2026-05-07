import 'package:flutter/material.dart';

// ══════════════════════════════════════════════════════════════════════════════
// WidgetDescriptor  (per-widget metadata for Gemini)
// ══════════════════════════════════════════════════════════════════════════════

/// Rich metadata about a single UI widget that Gemini can target.
///
/// Providing [description] and [properties] in the prompt lets Gemini select
/// semantically correct targets instead of guessing from widget IDs alone.
class WidgetDescriptor {
  /// Exact ID used in `UPDATE_WIDGET` `data.target`.
  final String id;

  /// One-line description of what this widget does / looks like (in French).
  final String description;

  /// Properties this widget actually reads from [DynamicUiState].
  /// Gemini will only use properties from this list.
  final List<String> properties;

  const WidgetDescriptor({
    required this.id,
    required this.description,
    this.properties = const [
      'backgroundColor', 'textColor', 'borderRadius',
      'visible', 'scale', 'text',
    ],
  });
}

// ══════════════════════════════════════════════════════════════════════════════
// ScreenContext  (data model)
// ══════════════════════════════════════════════════════════════════════════════

/// Describes the currently active screen for the AI agent.
///
/// Each screen registers itself via [ScreenContextState.setContext] so the
/// agent knows which widgets are available and can target them precisely.
class ScreenContext {
  /// Human-readable screen identifier (e.g. `"AuditAxesScreen"`).
  final String screenName;

  /// Rich widget descriptors — preferred over [visibleWidgets] when non-empty.
  final List<WidgetDescriptor> widgetDescriptors;

  /// IDs of active charts the agent can switch / recolor.
  final List<String> activeCharts;

  /// Fallback simple list (kept for backward compatibility).
  final List<String> visibleWidgets;

  const ScreenContext({
    required this.screenName,
    this.widgetDescriptors = const [],
    this.activeCharts      = const [],
    this.visibleWidgets    = const [],
  });

  @override
  String toString() =>
      'ScreenContext(screen=$screenName, '
      'widgets=${widgetDescriptors.length}, '
      'charts=${activeCharts.length})';
}

// ══════════════════════════════════════════════════════════════════════════════
// ScreenContextState  (ChangeNotifier)
// ══════════════════════════════════════════════════════════════════════════════

/// Holds the currently registered [ScreenContext].
///
/// Each screen calls [setContext] in its `initState` (post-frame) to
/// advertise itself to the global AI agent.
class ScreenContextState extends ChangeNotifier {
  ScreenContext _current = const ScreenContext(screenName: 'unknown');

  /// The most recently registered screen context.
  ScreenContext get current => _current;

  /// Register [ctx] as the current active screen.
  void setContext(ScreenContext ctx) {
    _current = ctx;
    debugPrint('[SCREEN_CONTEXT] active=${ctx.screenName} '
        '| widgets=${ctx.widgetDescriptors.map((w) => w.id).toList()} '
        '| charts=${ctx.activeCharts}');
    notifyListeners();
  }

  /// Clears context only when [screenName] is still the current owner.
  ///
  /// Safe to call from [dispose] — prevents wiping a context that was already
  /// replaced by a newly pushed screen.
  void clearIfOwner(String screenName) {
    if (_current.screenName == screenName) {
      _current = const ScreenContext(screenName: 'transitioning');
      debugPrint('[SCREEN_CONTEXT] cleared (was $screenName → transitioning)');
      notifyListeners();
    } else {
      debugPrint('[SCREEN_CONTEXT] clearIfOwner($screenName) skipped '
          '— current owner is "${_current.screenName}"');
    }
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// ScreenContextScope  (InheritedNotifier)
// ══════════════════════════════════════════════════════════════════════════════

/// Provides [ScreenContextState] to all descendants.
class ScreenContextScope extends InheritedNotifier<ScreenContextState> {
  const ScreenContextScope({
    super.key,
    required ScreenContextState notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Reactive — rebuilds the caller when screen changes.
  static ScreenContextState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ScreenContextScope>();
    assert(scope?.notifier != null, 'No ScreenContextScope found in tree.');
    return scope!.notifier!;
  }

  /// Non-reactive — safe for callbacks.
  static ScreenContextState? maybeOf(BuildContext context) {
    return (context
            .getElementForInheritedWidgetOfExactType<ScreenContextScope>()
            ?.widget as ScreenContextScope?)
        ?.notifier;
  }
}
