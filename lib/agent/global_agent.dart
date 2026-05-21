import 'package:flutter/material.dart';

import '../providers/agent_state.dart';
import '../providers/dynamic_chart_state.dart';
import '../providers/dynamic_ui_state.dart';
import 'agent_conversation.dart';
import 'screen_context.dart';

// ══════════════════════════════════════════════════════════════════════════════
// Global navigator key
// ══════════════════════════════════════════════════════════════════════════════

/// Assigned to [MaterialApp.navigatorKey] so the floating agent button
/// can show the panel from outside the Navigator's subtree.
final GlobalKey<NavigatorState> kNavigatorKey = GlobalKey<NavigatorState>();

// ══════════════════════════════════════════════════════════════════════════════
// Global singletons  (lazy — created on first access)
// ══════════════════════════════════════════════════════════════════════════════

/// Agent UI state shared across the entire app (last action / errors).
/// Provided via [AgentScope] in [GlobalAgentOverlay].
final AgentState kAgentState = AgentState();

/// Generic dynamic-UI engine (widget property overrides).
/// Provided via [DynamicUiScope] in [GlobalAgentOverlay].
final DynamicUiState kDynamicUiState = DynamicUiState();

/// Per-id chart type / colour for CHANGE_CHART.
final DynamicChartState kDynamicChartState = DynamicChartState();

/// Current screen registration — updated by each screen in initState.
/// Provided via [ScreenContextScope] in [GlobalAgentOverlay].
final ScreenContextState kScreenContext = ScreenContextState();

/// Agent conversation history — used directly by [AgentPanel].
final AgentConversationState kConversation = AgentConversationState();

// ══════════════════════════════════════════════════════════════════════════════
// Route observer  (real-time screen context synchronisation)
// ══════════════════════════════════════════════════════════════════════════════

/// Single global [RouteObserver] registered in [MaterialApp.navigatorObservers].
///
/// Every screen that uses [ScreenContextMixin] subscribes to this observer
/// so that screen context is refreshed automatically on push, pop, and resume.
final RouteObserver<ModalRoute<void>> kRouteObserver =
    RouteObserver<ModalRoute<void>>();
