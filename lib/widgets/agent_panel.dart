import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

import '../agent/agent_conversation.dart';
import '../agent/agent_executor.dart';
import '../agent/global_agent.dart';
import '../services/agent_service.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kGreen      = Color(0xFF3DAA6D);
const _kRed        = Color(0xFFD95F5F);
const _kPurple     = Color(0xFF7E57C2);

// ══════════════════════════════════════════════════════════════════════════════
// AgentPanel  — global AI agent bottom sheet
// ══════════════════════════════════════════════════════════════════════════════

/// The expandable conversation panel shown when the [AgentFab] is tapped.
///
/// Uses global singletons directly:
/// - [kConversation]  for message history
/// - [kScreenContext] for context-aware prompt enrichment
/// - [kConversation]  for message history
/// - [kScreenContext] for context-aware prompt enrichment
/// - [kAgentState] / [kDynamicUiState] / [kDynamicChartState] via [AgentContext]
class AgentPanel extends StatefulWidget {
  const AgentPanel({super.key});

  @override
  State<AgentPanel> createState() => _AgentPanelState();
}

class _AgentPanelState extends State<AgentPanel> {
  final _textCtrl   = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode  = FocusNode();

  @override
  void initState() {
    super.initState();
    kConversation.addListener(_onConversationChange);
    // Focus input after sheet is fully open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    kConversation.removeListener(_onConversationChange);
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onConversationChange() {
    if (mounted) {
      setState(() {});
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve:    Curves.easeOut,
        );
      }
    });
  }

  // ── Send command ─────────────────────────────────────────────────────────

  Future<void> _send() async {
    final prompt = _textCtrl.text.trim();
    if (prompt.isEmpty || kConversation.processing) return;

    final loc = AppLocalizations.of(context)!;

    _textCtrl.clear();
    HapticFeedback.lightImpact();

    // Add user message
    kConversation.addMessage(AgentMessage(
      role: AgentMessageRole.user,
      text: prompt,
    ));
    kConversation.setProcessing(true);

    try {
      final action = await AgentService.interpretCommand(
        prompt,
        screenContext: kScreenContext.current,
      );

      // Build context for the executor
      final ctx = AgentContext(
        state:             kAgentState,
        dynamicUiState:    kDynamicUiState,
        dynamicChartState: kDynamicChartState,
        screenContext:     kScreenContext.current,
      );

      final handled = await AgentExecutor.instance.execute(action, ctx);

      // Build human-readable feedback
      final feedback = _buildFeedback(
        loc,
        action.action,
        handled,
        action.data,
      );

      kConversation.addMessage(AgentMessage(
        role:          AgentMessageRole.agent,
        text:          feedback,
        actionName:    action.action,
        actionHandled: handled,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      kConversation.addMessage(AgentMessage(
        role: AgentMessageRole.error,
        text: msg,
      ));
    } finally {
      kConversation.setProcessing(false);
    }
  }

  String _buildFeedback(
    AppLocalizations loc,
    String action,
    bool handled,
    Map<String, dynamic> data,
  ) {
    if (!handled) return loc.agentFeedbackUnknown(action);
    switch (action) {
      case 'UPDATE_WIDGET':
        final target = data['target'] as String? ?? '?';
        final props  = (data['properties'] as Map?)?.keys.join(', ') ?? '';
        return loc.agentFeedbackUpdateWidget(target, props);
      case 'CHANGE_CHART':
        final type  = data['chartType'] as String? ?? '?';
        final color = data['color'] as String? ?? '';
        final colorPart = color.isNotEmpty ? ' ($color)' : '';
        return loc.agentFeedbackChangeChart(type, colorPart);
      default:
        return loc.agentFeedbackExecuted(action);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final screenH     = MediaQuery.of(context).size.height;

    return Container(
      height:     screenH * 0.72 + bottomInset,
      decoration: const BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          _buildHandle(),
          _buildHeader(),
          _buildContextChip(),
          Expanded(child: _buildMessageList()),
          if (kConversation.processing) _buildTypingIndicator(),
          _buildInputBar(bottomInset),
        ],
      ),
    );
  }

  // ── Handle ────────────────────────────────────────────────────────────────

  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Center(
        child: Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
            color:        _kCardBorder,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 4),
      child: Row(
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [_kPrimary, _kPurple],
              ),
              boxShadow: [
                BoxShadow(
                  color:      _kPrimary.withAlpha(60),
                  blurRadius: 10,
                  offset:     const Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.smart_toy_rounded,
              color: Colors.white,
              size:  16,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context)!.assistantIA,
                style: const TextStyle(
                  color:      _kTextDark,
                  fontSize:   15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                AppLocalizations.of(context)!.assistantSubtitle,
                style: const TextStyle(
                  color:    _kTextMedium,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const Spacer(),
          // Clear conversation
          if (kConversation.hasMessages)
            GestureDetector(
              onTap: kConversation.clear,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color:        _kBg,
                  borderRadius: BorderRadius.circular(10),
                  border:       Border.all(color: _kCardBorder),
                ),
                child: Text(
                  AppLocalizations.of(context)!.clearConversation,
                  style: TextStyle(
                    color:      _kTextMedium,
                    fontSize:   10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(Icons.close_rounded,
                color: _kTextMedium, size: 20),
          ),
        ],
      ),
    );
  }

  // ── Context chip ──────────────────────────────────────────────────────────

  Widget _buildContextChip() {
    final screen  = kScreenContext.current.screenName;
    final widgets = kScreenContext.current.visibleWidgets;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        width:   double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:        _kPrimary.withAlpha(12),
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: _kPrimary.withAlpha(40)),
        ),
        child: Row(
          children: [
            const Icon(Icons.location_on_rounded,
                size: 11, color: _kPrimary),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                'Écran actif: $screen'
                '${widgets.isNotEmpty ? "  •  Widgets: ${widgets.take(3).join(", ")}${widgets.length > 3 ? "…" : ""}" : ""}',
                style: const TextStyle(
                  color:      _kPrimary,
                  fontSize:   10,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Message list ─────────────────────────────────────────────────────────

  Widget _buildMessageList() {
    final msgs = kConversation.messages;

    if (msgs.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      controller:   _scrollCtrl,
      padding:      const EdgeInsets.fromLTRB(16, 4, 16, 8),
      itemCount:    msgs.length,
      itemBuilder:  (_, i) => _MessageBubble(msg: msgs[i]),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              shape:  BoxShape.circle,
              color:  _kPrimary.withAlpha(14),
              border: Border.all(color: _kPrimary.withAlpha(50)),
            ),
            child: const Icon(Icons.chat_bubble_outline_rounded,
                color: _kPrimary, size: 24),
          ),
          const SizedBox(height: 12),
          const Text(
            'Comment puis-je vous aider ?',
            style: TextStyle(
              color:      _kTextDark,
              fontSize:   14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Exemples : "Mets le graphe en radar vert"\n'
            '"Cache le bouton" · "Change la couleur en orange"',
            style: TextStyle(
              color:    _kTextMedium.withAlpha(180),
              fontSize: 11,
              height:   1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ── Typing indicator ─────────────────────────────────────────────────────

  Widget _buildTypingIndicator() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          _TypingDot(delay: 0),
          SizedBox(width: 4),
          _TypingDot(delay: 200),
          SizedBox(width: 4),
          _TypingDot(delay: 400),
          SizedBox(width: 8),
          Text(
            'Traitement…',
            style: TextStyle(
              color:    _kTextMedium,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // ── Input bar ─────────────────────────────────────────────────────────────

  Widget _buildInputBar(double bottomInset) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 8, 12, 12 + bottomInset),
      decoration: BoxDecoration(
        color:  Colors.white,
        border: Border(top: BorderSide(color: _kCardBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              constraints:
                  const BoxConstraints(minHeight: 44, maxHeight: 100),
              decoration: BoxDecoration(
                color:        _kBg,
                borderRadius: BorderRadius.circular(14),
                border:       Border.all(color: _kCardBorder),
              ),
              child: TextField(
                controller:   _textCtrl,
                focusNode:    _focusNode,
                maxLines:     null,
                enabled:      !kConversation.processing,
                onSubmitted:  (_) => _send(),
                textInputAction: TextInputAction.send,
                style: const TextStyle(
                  color:    _kTextDark,
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  hintText:       'Tapez une commande…',
                  hintStyle:      TextStyle(
                    color:    _kTextMedium.withAlpha(120),
                    fontSize: 13,
                  ),
                  border:         InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 11),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SendBtn(
            processing: kConversation.processing,
            onTap:      _send,
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _MessageBubble
// ══════════════════════════════════════════════════════════════════════════════

class _MessageBubble extends StatelessWidget {
  final AgentMessage msg;
  const _MessageBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final isUser  = msg.role == AgentMessageRole.user;
    final isError = msg.role == AgentMessageRole.error;

    final bg = isUser  ? _kPrimary
             : isError ? _kRed.withAlpha(20)
             : _kBg;
    final textColor = isUser  ? Colors.white
                    : isError ? _kRed
                    : _kTextDark;
    final align = isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: align,
        children: [
          // Role label
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 4, right: 4),
            child: Text(
              isUser  ? 'Vous'
              : isError ? 'Erreur'
              : 'Agent IA',
              style: TextStyle(
                color:      _kTextMedium.withAlpha(160),
                fontSize:   9,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),

          // Bubble
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color:        bg,
              borderRadius: BorderRadius.only(
                topLeft:     isUser
                    ? const Radius.circular(18)
                    : const Radius.circular(4),
                topRight:    isUser
                    ? const Radius.circular(4)
                    : const Radius.circular(18),
                bottomLeft:  const Radius.circular(18),
                bottomRight: const Radius.circular(18),
              ),
              border: isError
                  ? Border.all(color: _kRed.withAlpha(60))
                  : isUser
                      ? null
                      : Border.all(color: _kCardBorder),
              boxShadow: [
                BoxShadow(
                  color:      Colors.black.withAlpha(isUser ? 20 : 10),
                  blurRadius: 6,
                  offset:     const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  msg.text,
                  style: TextStyle(
                    color:    textColor,
                    fontSize: 13,
                    height:   1.45,
                  ),
                ),

                // Action badge for agent messages
                if (msg.actionName != null) ...[
                  const SizedBox(height: 6),
                  _ActionBadge(
                    name:    msg.actionName!,
                    success: msg.actionHandled ?? false,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Action badge ──────────────────────────────────────────────────────────────

class _ActionBadge extends StatelessWidget {
  final String name;
  final bool   success;

  const _ActionBadge({required this.name, required this.success});

  @override
  Widget build(BuildContext context) {
    final color = success ? _kGreen : _kRed;
    final icon  = success
        ? Icons.check_circle_rounded
        : Icons.cancel_rounded;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10, color: color),
        const SizedBox(width: 4),
        Text(
          name,
          style: TextStyle(
            color:      color,
            fontSize:   9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

// ── Send button ───────────────────────────────────────────────────────────────

class _SendBtn extends StatelessWidget {
  final bool        processing;
  final VoidCallback onTap;

  const _SendBtn({required this.processing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: processing ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width:  44,
        height: 44,
        decoration: BoxDecoration(
          color:        processing
              ? _kPrimary.withAlpha(100)
              : _kPrimary,
          borderRadius: BorderRadius.circular(14),
          boxShadow: processing
              ? null
              : [
                  BoxShadow(
                    color:      _kPrimary.withAlpha(80),
                    blurRadius: 10,
                    offset:     const Offset(0, 3),
                  ),
                ],
        ),
        child: processing
            ? const Center(
                child: SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(
                    color:       Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              )
            : const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size:  17,
              ),
      ),
    );
  }
}

// ── Typing dot (animated) ─────────────────────────────────────────────────────

class _TypingDot extends StatefulWidget {
  final int delay;
  const _TypingDot({required this.delay});

  @override
  State<_TypingDot> createState() => _TypingDotState();
}

class _TypingDotState extends State<_TypingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Transform.translate(
        offset: Offset(0, -3 * _ctrl.value),
        child:  Container(
          width:  6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _kPrimary.withAlpha(
                (80 + 100 * _ctrl.value).round()),
          ),
        ),
      ),
    );
  }
}
