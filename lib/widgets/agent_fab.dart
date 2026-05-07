import 'dart:math' as math;

import 'package:flutter/material.dart';

// ── Palette ────────────────────────────────────────────────────────────────
const _kPrimary = Color(0xFF2D7DD2);

// ══════════════════════════════════════════════════════════════════════════════
// AgentFabBody  — the animated visual for the floating AI button
// ══════════════════════════════════════════════════════════════════════════════

/// Pure visual widget for the floating AI assistant button.
///
/// Drag logic, position state, and tap handling live in
/// [GlobalAgentOverlay] so that [Positioned] is a direct child of [Stack].
///
/// This widget just renders the 52 × 52 circle with a pulsing glow.
class AgentFabBody extends StatelessWidget {
  /// Shared animation controller from [GlobalAgentOverlay].
  final AnimationController controller;

  const AgentFabBody({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        // Smooth sine curve for natural-feeling glow
        final glow = 0.4 + 0.6 * math.sin(controller.value * math.pi);

        return Container(
          width:  52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              // Pulsing glow ring
              BoxShadow(
                color:        _kPrimary.withAlpha((55 * glow).round()),
                blurRadius:   18 * glow,
                spreadRadius: 2,
              ),
              // Static drop shadow
              const BoxShadow(
                color:      Color(0x22000000),
                blurRadius: 8,
                offset:     Offset(0, 3),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.smart_toy_rounded,
              color: _kPrimary,
              size:  22,
            ),
          ),
        );
      },
    );
  }
}
