import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/label_value_row.dart';

class BarItem {
  const BarItem({
    required this.id,
    required this.label,
    required this.value,
    required this.valueText,
    this.note,
    this.flagged = false,
  });

  final String id;
  final String label;

  /// Decides the bar length (e.g. earned value in cents).
  final int value;
  final String valueText;
  final String? note; // e.g. "1 240 units"

  /// Shows a small ↓ warning icon (e.g. unusual drop in pace).
  final bool flagged;
}

/// What a full bar means.
enum BarScale {
  /// The longest bar = the top value (a ranking: who did the most).
  ofMax,

  /// A full bar = the sum of all items (a share: part of a whole, e.g. each
  /// worker's part of one job). Bars then add up to 100 % and two people
  /// with similar amounts no longer both look "complete".
  ofTotal,
}

/// A ranked list drawn as horizontal bars: name and value above, a bar
/// below. See [BarScale] for what the bar length means.
class BarList extends StatelessWidget {
  const BarList({
    super.key,
    required this.items,
    required this.emptyText,
    this.onTap,
    this.flagTooltip,
    this.scale = BarScale.ofMax,
  });

  final BarScale scale;

  final List<BarItem> items;
  final String emptyText;
  final ValueChanged<BarItem>? onTap;
  final String? flagTooltip;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Text(emptyText, style: AppText.small);
    final full = scale == BarScale.ofMax
        ? items.map((i) => i.value).fold<int>(0, math.max)
        : items.map((i) => math.max(0, i.value)).fold<int>(0, (a, b) => a + b);

    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap == null ? null : () => onTap!(items[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EdgeRow(
                    spacing: 8,
                    leading: Row(
                      children: [
                        if (items[i].flagged) ...[
                          Tooltip(
                            message: flagTooltip ?? '',
                            child: const Icon(Icons.trending_down, size: 16, color: AppColors.dangerMark),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            items[i].label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    trailing: Text(
                      items[i].valueText,
                      textAlign: TextAlign.end,
                      style: AppText.body.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 6),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final share = full <= 0 ? 0.0 : math.max(0, items[i].value) / full;
                      return Stack(
                        children: [
                          Container(
                            height: 10,
                            decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(5)),
                          ),
                          Container(
                            height: 10,
                            width: constraints.maxWidth * share,
                            decoration: BoxDecoration(
                              color: AppColors.accent, // same color for everyone - no "winner" highlight
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  if (items[i].note != null) ...[
                    const SizedBox(height: 4),
                    Text(items[i].note!, style: AppText.small),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
