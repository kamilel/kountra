import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';

/// A small bar chart for inside a card: rounded bars on light tracks, one
/// highlighted bar in the accent color (e.g. today), letters underneath. Each bar has
/// a tooltip with its exact value (tap or hover).
class MiniBars extends StatelessWidget {
  const MiniBars({
    super.key,
    required this.values,
    required this.labels,
    required this.tooltips,
    this.highlight,
    this.height = 96,
  });

  final List<int> values;
  final List<String> labels;
  final List<String> tooltips;
  final int? highlight;
  final double height;

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold<int>(0, math.max);
    // On a gradient card: white bars on faint white tracks, today fully white
    // and the other days slightly see-through.
    final hero = CardTone.isHero(context);
    final track = hero ? AppColors.onHeroTrack : AppColors.line;
    final bar = hero ? const Color(0x80FFFFFF) : AppColors.accentLight; // 50% white on gradient
    final highlightBar = hero ? AppColors.onHero : AppColors.accent;
    final label = hero ? AppColors.onHeroMuted : AppColors.muted;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Tooltip(
                    message: tooltips[i],
                    triggerMode: TooltipTriggerMode.tap,
                    child: Center(
                      child: SizedBox(
                        width: 10,
                        child: Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            Container(
                              decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(5)),
                            ),
                            FractionallySizedBox(
                              heightFactor: maxValue <= 0 || values[i] <= 0 ? 0 : math.max(values[i] / maxValue, 0.08),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: i == highlight ? highlightBar : bar,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(
                    color: i == highlight ? highlightBar : label,
                    letterSpacing: 0,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
