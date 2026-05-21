import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/action_plan_item.dart';
import '../repositories/action_plan_local_repository.dart';

const _kTextDark = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kSectionBg = Color(0xFFF5F8FD);

/// Progress bar color palette (industrial tiers).
Color actionPlanCompletionColor(int completionPercent) {
  return switch (completionPercent) {
    0 => const Color(0xFFE53935),
    25 => const Color(0xFFFF9800),
    50 => const Color(0xFFFFC107),
    75 => const Color(0xFF8BC34A),
    100 => const Color(0xFF43A047),
    _ => const Color(0xFF90A2B8),
  };
}

/// "Plan d'action" block for an axis detail sheet (radar / diagnostic).
class AxisActionPlanSection extends StatelessWidget {
  const AxisActionPlanSection({
    super.key,
    required this.axeName,
    required this.axisIndustrialPercent,
    required this.accentColor,
  });

  final String axeName;
  final double axisIndustrialPercent;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final highMaturity = axisIndustrialPercent >= 90.0;

    return ListenableBuilder(
      listenable: ActionPlanLocalRepository.instance,
      builder: (context, _) {
        final items =
            ActionPlanLocalRepository.instance.itemsForAxe(axeName);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  loc.actionPlanSectionTitle,
                  style: const TextStyle(
                    color: _kTextDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (highMaturity) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accentColor.withAlpha(60)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 22,
                      color: accentColor.withAlpha(230),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        loc.actionPlanHighMaturityHint,
                        style: TextStyle(
                          color: _kTextDark.withAlpha(230),
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            FilledButton.icon(
              onPressed: () =>
                  ActionPlanLocalRepository.instance.addForAxe(axeName),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(loc.actionPlanAddAction),
              style: FilledButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _kSectionBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kCardBorder),
                ),
                child: Text(
                  loc.actionPlanEmptyState,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _kTextMedium,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              )
            else
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _ActionPlanCard(
                    key: ValueKey(item.id),
                    item: item,
                    accentColor: accentColor,
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _ActionPlanCard extends StatefulWidget {
  const _ActionPlanCard({
    super.key,
    required this.item,
    required this.accentColor,
  });

  final ActionPlanItem item;
  final Color accentColor;

  @override
  State<_ActionPlanCard> createState() => _ActionPlanCardState();
}

class _ActionPlanCardState extends State<_ActionPlanCard> {
  late final TextEditingController _recommendationCtrl;
  late final TextEditingController _responsibleCtrl;
  late final FocusNode _recommendationFocus;
  late final FocusNode _responsibleFocus;
  late DateTime _deadline;
  late int _completion;
  late bool _isEditing;

  void _applyItemToFields(ActionPlanItem source) {
    _recommendationCtrl.text = source.recommendation;
    _responsibleCtrl.text = source.responsible;
    _deadline = source.deadline;
    _completion = source.completionPercent;
  }

  void _scrollFieldIntoView(FocusNode node) {
    void scroll() {
      if (!mounted || !node.hasFocus) return;
      final ctx = node.context;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.15,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      scroll();
      Future<void>.delayed(const Duration(milliseconds: 120), scroll);
    });
  }

  void _onRecommendationFocusChange() {
    if (_recommendationFocus.hasFocus && _isEditing) {
      _scrollFieldIntoView(_recommendationFocus);
    }
  }

  void _onResponsibleFocusChange() {
    if (_responsibleFocus.hasFocus && _isEditing) {
      _scrollFieldIntoView(_responsibleFocus);
    }
  }

  @override
  void initState() {
    super.initState();
    _recommendationCtrl = TextEditingController();
    _responsibleCtrl = TextEditingController();
    _recommendationFocus = FocusNode();
    _responsibleFocus = FocusNode();
    _recommendationFocus.addListener(_onRecommendationFocusChange);
    _responsibleFocus.addListener(_onResponsibleFocusChange);
    _isEditing = widget.item.pendingFirstSave;
    _applyItemToFields(widget.item);
  }

  @override
  void didUpdateWidget(covariant _ActionPlanCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _isEditing = widget.item.pendingFirstSave;
      _applyItemToFields(widget.item);
      return;
    }
    if (!_isEditing) {
      _applyItemToFields(widget.item);
    }
  }

  @override
  void dispose() {
    _recommendationFocus
      ..removeListener(_onRecommendationFocusChange)
      ..dispose();
    _responsibleFocus
      ..removeListener(_onResponsibleFocusChange)
      ..dispose();
    _recommendationCtrl.dispose();
    _responsibleCtrl.dispose();
    super.dispose();
  }

  String _formatDate(BuildContext context) {
    final locale = Localizations.localeOf(context);
    if (locale.languageCode == 'en') {
      return DateFormat.yMMMMd('en_GB').format(_deadline);
    }
    return DateFormat.yMMMMd('fr_FR').format(_deadline);
  }

  Future<void> _pickDeadline(BuildContext context) async {
    if (!_isEditing) return;
    final loc = AppLocalizations.of(context)!;
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: loc.actionPlanSelectDate,
      locale: Localizations.localeOf(context),
    );
    if (picked != null) {
      setState(() => _deadline = picked);
    }
  }

  Future<void> _save() async {
    final updated = widget.item.copyWith(
      recommendation: _recommendationCtrl.text.trim(),
      responsible: _responsibleCtrl.text.trim(),
      deadline: _deadline,
      completionPercent: _completion,
    );
    await ActionPlanLocalRepository.instance.update(updated);
    if (!mounted) return;
    setState(() => _isEditing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.actionPlanSaved),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final loc = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.actionPlanDeleteConfirmTitle),
        content: Text(loc.actionPlanDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(loc.actionPlanRemove),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await ActionPlanLocalRepository.instance.delete(widget.item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final barColor = actionPlanCompletionColor(_completion);
    final fieldFill = _isEditing ? _kSectionBg : _kSectionBg.withAlpha(200);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            child: LinearProgressIndicator(
              value: _completion / 100.0,
              minHeight: 5,
              backgroundColor: barColor.withAlpha(45),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  loc.actionPlanRecommendation,
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _recommendationCtrl,
                  focusNode: _recommendationFocus,
                  readOnly: !_isEditing,
                  minLines: 3,
                  maxLines: 6,
                  onTap: !_isEditing
                      ? null
                      : () => _scrollFieldIntoView(_recommendationFocus),
                  style: TextStyle(
                    color: _kTextDark.withAlpha(_isEditing ? 255 : 235),
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        _isEditing ? loc.actionPlanRecommendationHint : null,
                    filled: true,
                    fillColor: fieldFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: widget.accentColor.withAlpha(200),
                        width: 1.4,
                      ),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.actionPlanResponsible,
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _responsibleCtrl,
                  focusNode: _responsibleFocus,
                  readOnly: !_isEditing,
                  onTap: !_isEditing
                      ? null
                      : () => _scrollFieldIntoView(_responsibleFocus),
                  style: TextStyle(
                    color: _kTextDark.withAlpha(_isEditing ? 255 : 235),
                    fontSize: 13.5,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        _isEditing ? loc.actionPlanResponsibleHint : null,
                    filled: true,
                    fillColor: fieldFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: widget.accentColor.withAlpha(200),
                        width: 1.4,
                      ),
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _kCardBorder),
                    ),
                    contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.actionPlanDeadline,
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed:
                      _isEditing ? () => _pickDeadline(context) : null,
                  icon: Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: _isEditing ? _kTextDark : _kTextMedium,
                  ),
                  label: Text(
                    _formatDate(context),
                    style: TextStyle(
                      color: _isEditing ? _kTextDark : _kTextMedium,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kTextDark,
                    disabledForegroundColor: _kTextMedium,
                    side: BorderSide(
                      color: _isEditing
                          ? _kCardBorder
                          : _kCardBorder.withAlpha(160),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.actionPlanProgress,
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: barColor,
                    inactiveTrackColor: barColor.withAlpha(60),
                    thumbColor: widget.accentColor,
                    overlayColor: widget.accentColor.withAlpha(36),
                    trackHeight: 3.5,
                  ),
                  child: Slider(
                    value: _completion.toDouble().clamp(0.0, 100.0),
                    min: 0,
                    max: 100,
                    divisions: 4,
                    label: loc.actionPlanProgressPercent(_completion),
                    onChanged: _isEditing
                        ? (v) {
                            setState(() {
                              _completion =
                                  ActionPlanItem.normalizeCompletion(v.round());
                            });
                          }
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_isEditing)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(loc.actionPlanSave),
                          style: FilledButton.styleFrom(
                            backgroundColor: widget.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => _isEditing = true),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(loc.actionPlanEdit),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: widget.accentColor,
                            side: BorderSide(
                              color: widget.accentColor.withAlpha(120),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmDelete(context),
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 18),
                        label: Text(loc.actionPlanRemove),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFC62828),
                          side: const BorderSide(color: Color(0xFFE0A4A4)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
