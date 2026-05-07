/// Parsed response from POST /api/agent/interpret.
///
/// The backend returns:
/// ```json
/// {
///   "action":  "CHANGE_CHART",
///   "success": true,
///   "data": { "chartType": "RADAR", "color": "GREEN" }
/// }
/// ```
class AgentAction {
  /// Raw action string exactly as returned by the backend (e.g. "CHANGE_CHART").
  final String action;

  /// Whether the backend successfully interpreted the prompt.
  final bool success;

  /// Action-specific payload. Shape depends on [action].
  final Map<String, dynamic> data;

  const AgentAction({
    required this.action,
    required this.success,
    required this.data,
  });

  factory AgentAction.fromJson(Map<String, dynamic> json) {
    return AgentAction(
      action:  (json['action']  as String?)?.toUpperCase().trim() ?? 'UNKNOWN',
      success: (json['success'] as bool?)  ?? false,
      data:    (json['data']    as Map<String, dynamic>?) ?? const {},
    );
  }

  /// Convenience: returns a failed no-op action.
  factory AgentAction.unknown(String raw) => AgentAction(
    action: raw.toUpperCase(),
    success: false,
    data: const {},
  );

  Map<String, dynamic> toJson() => {
    'action':  action,
    'success': success,
    'data':    data,
  };

  @override
  String toString() =>
      'AgentAction(action=$action, success=$success, data=$data)';
}
