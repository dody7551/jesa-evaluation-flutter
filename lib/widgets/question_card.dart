import 'package:flutter/material.dart';

import '../models/question.dart';
import '../utils/score_engine.dart';

// ── Palette (alignée sur le QuizScreen) ──────────────────────────────────────
const _kPrimary    = Color(0xFF2D7DD2);
const _kBg         = Color(0xFFF0F5FB);
const _kTextDark   = Color(0xFF1A2B42);
const _kTextMedium = Color(0xFF4A6080);
const _kCardBorder = Color(0xFFD0E3F5);
const _kRed    = Color(0xFFD95F5F);
const _kOrange = Color(0xFFE67E22);
const _kGreen  = Color(0xFF3DAA6D);

// A=1, B=2, C=3, D=4
const _keyToValue = {'A': 1, 'B': 2, 'C': 3, 'D': 4};

String ratingLabel(BuildContext context, int value) {
  final en = Localizations.localeOf(context).languageCode == 'en';
  return levelLabel(value.clamp(1, 4), english: en);
}

Color getColor(int value) => switch (value) {
      1 => _kRed,
      2 => _kOrange,
      3 => _kGreen,
      4 => _kPrimary,
      _ => Colors.grey,
    };

IconData _getIcon(int value) => switch (value) {
      1 => Icons.sentiment_very_dissatisfied_rounded,
      2 => Icons.sentiment_neutral_rounded,
      3 => Icons.sentiment_satisfied_rounded,
      4 => Icons.sentiment_very_satisfied_rounded,
      _ => Icons.circle_outlined,
    };

// ── Carte question (glass) ────────────────────────────────────────────────────

class QuestionCard extends StatelessWidget {
  final Question question;
  final int questionIndex;
  final String? selectedAnswer;
  final void Function(int questionIndex, String answer) onAnswerSelected;

  const QuestionCard({
    super.key,
    required this.question,
    required this.questionIndex,
    required this.selectedAnswer,
    required this.onAnswerSelected,
  });

  @override
  Widget build(BuildContext context) {
    final options = {
      'A': question.optionA,
      'B': question.optionB,
      'C': question.optionC,
      'D': question.optionD,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kCardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── En-tête : numéro + catégorie ─────────────────
                  _buildHeader(),
                  const SizedBox(height: 14),

                  // ── Texte de la question ──────────────────────────
                  Text(
                    question.text,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      height: 1.4,
                      color: _kTextDark,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── Options de réponse ────────────────────────────
                  ...options.entries.map(
                    (e) => _OptionButton(
                      optionKey:  e.key,
                      optionText: e.value,
                      isSelected: selectedAnswer == e.key,
                      onTap: () => onAnswerSelected(questionIndex, e.key),
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Badge numéro question (dégradé)
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _kPrimary,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _kPrimary.withAlpha(60),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            'Q${questionIndex + 1}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Badge catégorie (verre)
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _kBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _kCardBorder),
          ),
          child: Text(
            question.category,
            style: const TextStyle(
              color: _kTextMedium,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Bouton option de réponse ──────────────────────────────────────────────────

class _OptionButton extends StatelessWidget {
  final String optionKey;
  final String optionText;
  final bool   isSelected;
  final VoidCallback onTap;

  const _OptionButton({
    required this.optionKey,
    required this.optionText,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final value      = _keyToValue[optionKey]!;
    final levelColor = getColor(value);
    final label      = ratingLabel(context, value);
    final icon       = _getIcon(value);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          splashColor: levelColor.withAlpha(30),
          highlightColor: levelColor.withAlpha(15),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: isSelected
                  ? levelColor.withAlpha(28)
                  : _kBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? levelColor.withAlpha(180)
                    : _kCardBorder,
                width: isSelected ? 1.5 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: levelColor.withAlpha(40),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                // ── Icône niveau ───────────────────────────────────
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? levelColor.withAlpha(50)
                        : levelColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: levelColor.withAlpha(
                          isSelected ? 180 : 60),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(icon, color: levelColor, size: 22),
                ),
                const SizedBox(width: 12),

                // ── Texte ──────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge niveau industriel (1–4)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: levelColor.withAlpha(
                              isSelected ? 50 : 20),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? levelColor
                                : levelColor.withAlpha(200),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Texte de l'option
                      Text(
                        optionText,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: isSelected ? _kTextDark : _kTextMedium,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Check sélectionné ──────────────────────────────
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: isSelected
                      ? Icon(
                          Icons.check_circle_rounded,
                          key: const ValueKey('check'),
                          color: levelColor,
                          size: 22,
                        )
                      : const SizedBox(
                          key: ValueKey('empty'), width: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
