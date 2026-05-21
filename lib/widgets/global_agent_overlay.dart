import 'package:flutter/material.dart';

import '../agent/global_agent.dart';
import '../agent/screen_context.dart';
import '../providers/agent_state.dart';
import '../providers/dynamic_chart_state.dart';
import '../providers/dynamic_ui_state.dart';
import 'agent_fab.dart';
import 'agent_panel.dart';

// ══════════════════════════════════════════════════════════════════════════════
// GlobalAgentOverlay
// ══════════════════════════════════════════════════════════════════════════════

/// Injected via [MaterialApp.builder].
///
/// ## What it does
/// 1. Provides [DynamicChartScope], [DynamicUiScope], [AgentScope], [ScreenContextScope] globally.
/// 2. Inserts the floating AI button as an [OverlayEntry] directly into the
///    Navigator's [Overlay] — the same mechanism used by Flutter's own dialogs
///    and sheets. This guarantees:
///    - [Positioned] works correctly (Overlay's _Theatre uses StackParentData)
///    - The FAB persists across every navigation push/pop
///    - No clipping from intermediate widgets
///
/// ## Why NOT a Stack inside MaterialApp.builder
/// [MaterialApp.builder]'s child is wrapped by several internal Flutter
/// widgets before it reaches our code.  Putting a [Positioned] inside a
/// [StatefulWidget]'s [build] that sits inside that chain causes layout
/// ambiguity — [Positioned] only applies when it is a LITERAL direct child
/// in a [Stack.children] list, not buried inside widget build methods.
class GlobalAgentOverlay extends StatefulWidget {
  final Widget child;
  const GlobalAgentOverlay({super.key, required this.child});

  @override
  State<GlobalAgentOverlay> createState() => _GlobalAgentOverlayState();
}

class _GlobalAgentOverlayState extends State<GlobalAgentOverlay>
    with SingleTickerProviderStateMixin {

  // ── Overlay entry (the FAB lives here) ────────────────────────────────────
  OverlayEntry? _fabEntry;

  // ── FAB position ─────────────────────────────────────────────────────────
  Offset _fabPos = const Offset(300, 600); // safe default until first frame

  // ── Drag state ────────────────────────────────────────────────────────────
  Offset? _panOrigin;
  bool    _wasDrag = false;

  // ── Pulse animation ───────────────────────────────────────────────────────
  late final AnimationController _pulseCtrl;

  static const double _fabSize   = 52;
  static const double _edgePad   = 16;
  static const double _topMinY   = 60;
  static const double _bottomPad = 96;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    debugPrint('[GlobalAgentOverlay] initState');

    // Mount the FAB after the first frame so the Navigator's Overlay exists.
    WidgetsBinding.instance.addPostFrameCallback((_) => _mountFab());
  }

  @override
  void dispose() {
    _removeFab();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── FAB mounting ──────────────────────────────────────────────────────────

  void _mountFab() {
    // Update position to proper bottom-right using real screen dimensions.
    if (mounted) {
      final size = MediaQuery.of(context).size;
      _fabPos = Offset(
        size.width  - _fabSize - _edgePad,
        size.height - _fabSize - _bottomPad,
      );
      debugPrint('[GlobalAgentOverlay] screen=${size.width}×${size.height}, '
          'fabPos=$_fabPos');
    }

    final overlay = kNavigatorKey.currentState?.overlay;
    if (overlay == null) {
      debugPrint('[GlobalAgentOverlay] ERROR — overlay is null, retrying…');
      // Retry one frame later in case the Navigator isn't ready yet.
      WidgetsBinding.instance.addPostFrameCallback((_) => _mountFab());
      return;
    }

    _fabEntry = OverlayEntry(builder: (_) => _buildFab());
    overlay.insert(_fabEntry!);
    debugPrint('[GlobalAgentOverlay] ✓ FAB inserted into overlay');
  }

  void _removeFab() {
    _fabEntry?.remove();
    _fabEntry = null;
  }

  // ── FAB widget (rebuilt on every drag update) ─────────────────────────────

  Widget _buildFab() {
    // Positioned works correctly here because Overlay uses _Theatre which
    // applies StackParentData — exactly like a Stack.
    return Positioned(
      left: _fabPos.dx,
      top:  _fabPos.dy,
      child: GestureDetector(
        behavior:    HitTestBehavior.opaque,
        onPanStart:  _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd:    _onPanEnd,
        child:       AgentFabBody(controller: _pulseCtrl),
      ),
    );
  }

  // ── Gesture handlers ──────────────────────────────────────────────────────

  void _onPanStart(DragStartDetails d) {
    _panOrigin = d.localPosition;
    _wasDrag   = false;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final dist = _panOrigin == null
        ? 0.0
        : (d.localPosition - _panOrigin!).distance;
    if (dist > 8) _wasDrag = true;
    _fabPos += d.delta;
    _fabEntry?.markNeedsBuild(); // rebuild only the overlay entry, not the whole tree
  }

  void _onPanEnd(DragEndDetails _) {
    if (_wasDrag) {
      _snapToEdge();
    } else {
      _openPanel();
    }
    _panOrigin = null;
    _wasDrag   = false;
  }

  void _snapToEdge() {
    if (!mounted) return;
    final size    = MediaQuery.of(context).size;
    final isLeft  = _fabPos.dx + _fabSize / 2 < size.width / 2;
    final targetX = isLeft ? _edgePad : size.width - _fabSize - _edgePad;
    final clampY  = _fabPos.dy.clamp(_topMinY, size.height - _fabSize - _bottomPad);
    _fabPos = Offset(targetX, clampY);
    _fabEntry?.markNeedsBuild();
  }

  // ── Open agent panel ──────────────────────────────────────────────────────

  void _openPanel() {
    // Use the overlay's own context — it IS a descendant of the Navigator,
    // so showModalBottomSheet can find the Navigator via Navigator.of(ctx).
    final navCtx = kNavigatorKey.currentState?.overlay?.context;
    if (navCtx == null) {
      debugPrint('[GlobalAgentOverlay] overlay context null — cannot open panel');
      return;
    }
    debugPrint('[GlobalAgentOverlay] opening AgentPanel');

    _pulseCtrl.stop();
    showModalBottomSheet<void>(
      context:            navCtx,
      isScrollControlled: true,
      backgroundColor:    Colors.transparent,
      builder:            (_) => const AgentPanel(),
    ).whenComplete(() {
      if (mounted) _pulseCtrl.repeat(reverse: true);
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    debugPrint('[GlobalAgentOverlay] build');
    // No Stack here — the FAB lives in the Navigator's Overlay instead.
    return DynamicChartScope(
      notifier: kDynamicChartState,
      child: DynamicUiScope(
        notifier: kDynamicUiState,
        child: AgentScope(
          notifier: kAgentState,
          child: ScreenContextScope(
            notifier: kScreenContext,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
