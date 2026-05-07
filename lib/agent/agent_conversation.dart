import 'package:flutter/foundation.dart';

// ══════════════════════════════════════════════════════════════════════════════
// AgentMessageRole
// ══════════════════════════════════════════════════════════════════════════════

enum AgentMessageRole { user, agent, error }

// ══════════════════════════════════════════════════════════════════════════════
// AgentMessage  (immutable data)
// ══════════════════════════════════════════════════════════════════════════════

/// A single entry in the agent conversation history.
class AgentMessage {
  final AgentMessageRole role;
  final String           text;
  final DateTime         timestamp;

  /// Optional: name of the action that was executed (e.g. `"UPDATE_WIDGET"`).
  final String? actionName;

  /// Whether the action was handled successfully by the executor.
  final bool? actionHandled;

  AgentMessage({
    required this.role,
    required this.text,
    this.actionName,
    this.actionHandled,
  }) : timestamp = DateTime.now();
}

// ══════════════════════════════════════════════════════════════════════════════
// AgentConversationState  (ChangeNotifier)
// ══════════════════════════════════════════════════════════════════════════════

/// Holds the full conversation history and the current processing flag.
///
/// Used directly via the global [kConversation] singleton — no InheritedWidget
/// needed since only [AgentPanel] consumes it.
class AgentConversationState extends ChangeNotifier {
  final List<AgentMessage> _messages    = [];
  bool                     _processing  = false;

  /// All messages (newest last).
  List<AgentMessage> get messages    => List.unmodifiable(_messages);

  /// True while waiting for a backend response.
  bool               get processing  => _processing;

  bool               get hasMessages => _messages.isNotEmpty;

  // ── Mutations ─────────────────────────────────────────────────────────────

  void addMessage(AgentMessage msg) {
    _messages.add(msg);
    debugPrint('[Conversation] ${msg.role.name}: "${msg.text.substring(0, msg.text.length.clamp(0, 80))}…"');
    notifyListeners();
  }

  void setProcessing(bool v) {
    if (_processing == v) return;
    _processing = v;
    notifyListeners();
  }

  void clear() {
    _messages.clear();
    _processing = false;
    notifyListeners();
  }
}
