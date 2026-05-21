import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../utils/score_engine.dart';

/// Milestones (%, niveau industriel) pour libellés alignés sur le tube vertical.
const List<(double, int)> kIndustrialThermometerZoneAnchors = [
  (100.0, 4),
  (70.0, 3),
  (35.0, 2),
  (0.0, 1),
];

double _zoneLabelTop({
  required double markPercent,
  required double trackHeight,
  required double rowHeight,
}) {
  final yCenter = (1.0 - markPercent / 100.0) * trackHeight;
  return (yCenter - rowHeight / 2)
      .clamp(0.0, math.max(0.0, trackHeight - rowHeight));
}

/// Reusable industrial thermometer: 0–100 % with zones aligned to [industrialDiscreteLevelFromPercent].
class IndustrialThermometerWidget extends StatefulWidget {
  /// Display percentage (0–100), typically industrial % from [score_engine].
  final double scorePercent;

  /// When true, fill is vertical (0 % bottom, 100 % top). When false, horizontal (0 % left).
  final bool vertical;

  /// Main track size: height if [vertical], else thickness of the bar.
  final double height;

  /// Length of the track in horizontal mode (ignored when [vertical] is true).
  final double width;

  final bool animated;
  final bool english;
  final String? caption;

  const IndustrialThermometerWidget({
    super.key,
    required this.scorePercent,
    this.vertical = true,
    this.height = 240,
    this.width = 300,
    this.animated = true,
    this.english = false,
    this.caption,
  });

  @override
  State<IndustrialThermometerWidget> createState() =>
      _IndustrialThermometerWidgetState();
}

class _IndustrialThermometerWidgetState extends State<IndustrialThermometerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _tween;
  double _displayPct = 0;

  static const _d = Duration(milliseconds: 680);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _d);
    final target = widget.scorePercent.clamp(0.0, 100.0);
    final start = widget.animated ? 0.0 : target;
    _displayPct = start;
    _tween = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.addListener(() {
      setState(() => _displayPct = _tween.value);
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && kDebugMode) {
        _logThermometer(_displayPct);
      }
    });
    if (widget.animated) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
      _displayPct = target;
    }
    if (kDebugMode && !widget.animated) {
      _logThermometer(target);
    }
  }

  @override
  void didUpdateWidget(covariant IndustrialThermometerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scorePercent != widget.scorePercent ||
        oldWidget.animated != widget.animated) {
      final target = widget.scorePercent.clamp(0.0, 100.0);
      final from = widget.animated ? _displayPct : target;
      _tween = Tween<double>(begin: from, end: target).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      if (widget.animated) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 1.0;
        setState(() => _displayPct = target);
        if (kDebugMode) _logThermometer(target);
      }
    }
  }

  void _logThermometer(double pct) {
    final lbl = industrialMaturityLabelFromPercent(
      pct,
      english: widget.english,
      logLabel: false,
    );
    debugPrint('[THERMOMETER] score=${pct.round()} level=$lbl');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = _displayPct.clamp(0.0, 100.0);
    final ratio = (pct / 100).clamp(0.0, 1.0);
    final label = industrialMaturityLabelFromPercent(
      pct,
      english: widget.english,
      logLabel: false,
    );
    final accent = industrialGaugeColorForPercent(pct);

    // Zone flex (40 / 30 / 20 / 10)%  → [0,40), [40,70), [70,90), [90,100]
    const zoneFlexR = [40, 30, 20, 10];
    const zoneFlexVerticalTopDown = [10, 20, 30, 40];
    // Vertical: top = high %; horizontal: left = 0 %.
    const verticalLevelsTopToBottom = [4, 3, 2, 1];
    const horizontalLevelsLtr = [1, 2, 3, 4];

    if (widget.vertical) {
      final trackH = widget.height.clamp(120.0, 520.0);
      const trackW = 52.0;
      final screenW = MediaQuery.sizeOf(context).width;
      final narrow = screenW < 360;
      final zoneMarkFs = narrow ? 10.5 : 12.0;
      final zoneNameFs = narrow ? 9.5 : 11.0;
      final zoneRowH = narrow ? 30.0 : 36.0;
      final tubeToLabelsGap = narrow ? 6.0 : 10.0;
      // Fixed-width label column so the tube+labels row does not stretch full width
      // (avoids empty space on the right and keeps the block visually centered).
      const blockHorizontalMargin = 32.0;
      final labelColumnWidth = (screenW -
              trackW -
              tubeToLabelsGap -
              blockHorizontalMargin)
          .clamp(96.0, 190.0);

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            '${pct.round()}%',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize:   38,
              fontWeight: FontWeight.w800,
              color:      accent,
              height:     1.0,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize:   15,
              fontWeight: FontWeight.w700,
              color:      accent,
              letterSpacing: -0.2,
            ),
          ),
          if (widget.caption != null) ...[
            const SizedBox(height: 6),
            Text(
              widget.caption!,
              style: const TextStyle(
                fontSize:   12,
                color:      Color(0xFF4A6080),
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              height: trackH,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: trackW,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Column(
                            children: List.generate(4, (i) {
                              final lvl = verticalLevelsTopToBottom[i];
                              final flex = zoneFlexVerticalTopDown[i];
                              return Expanded(
                                flex: flex,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        industrialLevelColor(lvl)
                                            .withAlpha(210),
                                        industrialLevelColor(lvl)
                                            .withAlpha(255),
                                      ],
                                    ),
                                    border: Border(
                                      top: i > 0
                                          ? BorderSide(
                                              color:
                                                  Colors.white.withAlpha(36),
                                              width: 1,
                                            )
                                          : BorderSide.none,
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        // Inner gloss
                        IgnorePointer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Colors.white.withAlpha(24),
                                    Colors.transparent,
                                    Colors.black.withAlpha(18),
                                  ],
                                  stops: const [0.0, 0.45, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment(0, 1.0 - 2.0 * ratio),
                          child: Container(
                            width: trackW + 14,
                            height: 6,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(4),
                              border:
                                  Border.all(color: Colors.white, width: 1.2),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withAlpha(120),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(width: tubeToLabelsGap),
                SizedBox(
                  width: labelColumnWidth,
                  height: trackH,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      for (final zone in kIndustrialThermometerZoneAnchors)
                        Positioned(
                          top: _zoneLabelTop(
                            markPercent: zone.$1,
                            trackHeight: trackH,
                            rowHeight: zoneRowH,
                          ),
                          left: 0,
                          right: 0,
                          height: zoneRowH,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${zone.$1.round()}%',
                                    style: TextStyle(
                                      fontSize: zoneMarkFs,
                                      fontWeight: FontWeight.w800,
                                      color: industrialLevelColor(zone.$2),
                                      height: 1.05,
                                    ),
                                  ),
                                  Text(
                                    levelLabel(zone.$2, english: widget.english),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: zoneNameFs,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF546E7A),
                                      height: 1.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            ),
          ),
        ],
      );
    }

    // ── Horizontal ─────────────────────────────────────────────────────────
    final trackW = widget.width.clamp(200.0, 560.0);
    const trackThick = 48.0;
    final h = widget.height.clamp(56.0, 120.0);

    return SizedBox(
      width: trackW,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${pct.round()}%',
              style: TextStyle(
                fontSize:   28,
                fontWeight: FontWeight.w800,
                color:      accent,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize:   14,
                  fontWeight: FontWeight.w700,
                  color:      accent,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (widget.caption != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.caption!,
            style: const TextStyle(
              fontSize:   12,
              color:      Color(0xFF4A6080),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(
          child: SizedBox(
            width: trackW,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                Align(
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: trackW,
                      height: trackThick,
                      child: Row(
                        children: List.generate(4, (i) {
                          final lvl = horizontalLevelsLtr[i];
                          return Expanded(
                            flex: zoneFlexR[i],
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    industrialLevelColor(lvl).withAlpha(210),
                                    industrialLevelColor(lvl).withAlpha(255),
                                  ],
                                ),
                                border: Border(
                                  left: i > 0
                                      ? BorderSide(
                                          color: Colors.white.withAlpha(36),
                                          width: 1,
                                        )
                                      : BorderSide.none,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: (ratio * trackW).clamp(0.0, trackW) - 3,
                  top: (h - trackThick - 10) / 2,
                  child: Container(
                    width: 6,
                    height: trackThick + 10,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: Colors.white, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withAlpha(110),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      ),
    );
  }
}
