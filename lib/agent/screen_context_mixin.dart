import 'package:flutter/material.dart';

import 'global_agent.dart';
import 'screen_context.dart';

// ══════════════════════════════════════════════════════════════════════════════
// ScreenContextMixin
// ══════════════════════════════════════════════════════════════════════════════

/// Attach this mixin to any [State] that needs to register and keep the global
/// [ScreenContext] up-to-date while the screen is active.
///
/// ## What it does
///
/// | Lifecycle event      | Action                                             |
/// |----------------------|----------------------------------------------------|
/// | `initState` (manual) | First registration via `addPostFrameCallback`      |
/// | `didPush`            | Route pushed → register context                    |
/// | `didPopNext`         | Child route popped, this screen resumed → register |
/// | `didPop`             | This screen popped → clear context                 |
/// | `dispose`            | Unsubscribe + clear context if still owner         |
///
/// ## Usage
///
/// ```dart
/// class _MyScreenState extends State<MyScreen> with ScreenContextMixin {
///   @override
///   ScreenContext buildScreenContext() => const ScreenContext(
///         screenName: 'MyScreen',
///         widgetDescriptors: [
///           WidgetDescriptor(id: 'myButton', description: '…'),
///         ],
///       );
///
///   @override
///   void initState() {
///     super.initState();
///     // existing init…
///     registerContext(); // first registration
///   }
/// }
/// ```
///
/// [buildScreenContext] is called every time the context needs to be refreshed,
/// so it may reference widget properties that change over time.
mixin ScreenContextMixin<T extends StatefulWidget> on State<T>
    implements RouteAware {
  // ── Abstract ──────────────────────────────────────────────────────────────

  /// Returns the [ScreenContext] for this screen.
  ///
  /// Called on every registration event — do NOT cache the result.
  ScreenContext buildScreenContext();

  // ── Public helpers ────────────────────────────────────────────────────────

  /// Registers this screen's context immediately (or post-frame when called
  /// inside [initState]).
  ///
  /// Call this once at the end of [initState] as a safety net in case
  /// [didPush] fires before the [RouteObserver] subscription is ready.
  void registerContext() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _doRegister();
    });
  }

  // ── Private ───────────────────────────────────────────────────────────────

  void _doRegister() {
    final ctx = buildScreenContext();
    debugPrint('[SCREEN_CONTEXT] active=${ctx.screenName}');
    debugPrint('[SCREEN_CONTEXT] widgets='
        '${ctx.widgetDescriptors.map((w) => w.id).toList()}');
    kScreenContext.setContext(ctx);
  }

  void _doClear() {
    kScreenContext.clearIfOwner(buildScreenContext().screenName);
  }

  // ── Lifecycle overrides ───────────────────────────────────────────────────

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe every time dependencies change (handles hot-restart, etc.).
    final route = ModalRoute.of(context);
    if (route != null) {
      kRouteObserver.subscribe(this, route as ModalRoute<void>);
    }
  }

  @override
  void dispose() {
    kRouteObserver.unsubscribe(this);
    _doClear();
    super.dispose();
  }

  // ── RouteAware callbacks ──────────────────────────────────────────────────

  /// This route was pushed → register context.
  @override
  void didPush() => _doRegister();

  /// A child route was popped → this screen is visible again → re-register.
  @override
  void didPopNext() {
    debugPrint('[SCREEN_CONTEXT] resumed=${buildScreenContext().screenName}');
    _doRegister();
  }

  /// This route was popped → clear context.
  @override
  void didPop() => _doClear();

  /// A child route was pushed on top → leave context alone
  /// (the child will register its own context).
  @override
  void didPushNext() {}
}
