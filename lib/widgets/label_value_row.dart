import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// The layout behind every "name ........ value" line in the app.
///
/// [leading] takes all the free width; [trailing] hugs the RIGHT edge, so
/// values in a list line up under each other no matter how long the names
/// are. The trailing part may use at most [maxTrailingFraction] of the row
/// and wraps inside that instead of overflowing.
///
/// (The earlier version gave the value a `Flexible`, which reserves half
/// the row for it - short values then started in the middle of the row
/// instead of at the right edge.)
class EdgeRow extends StatelessWidget {
  const EdgeRow({
    super.key,
    required this.leading,
    required this.trailing,
    this.baseline = true,
    this.spacing = 12,
    this.maxTrailingFraction = 0.5,
  });

  final Widget leading;
  final Widget trailing;

  /// true = texts sit on one text line; false = vertically centred
  /// (for rows with icons/badges).
  final bool baseline;
  final double spacing;
  final double maxTrailingFraction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: baseline ? CrossAxisAlignment.baseline : CrossAxisAlignment.center,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: leading),
          SizedBox(width: spacing),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * maxTrailingFraction),
            child: trailing,
          ),
        ],
      ),
    );
  }
}

/// A label on the left and a value on the right edge, on the same text line.
class LabelValueRow extends StatelessWidget {
  const LabelValueRow({
    super.key,
    required this.label,
    required this.value,
    this.labelStyle = AppText.small,
    this.valueStyle = AppText.body,
  });

  final String label;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return EdgeRow(
      leading: Text(label, style: labelStyle),
      trailing: Text(value, style: valueStyle, textAlign: TextAlign.end),
    );
  }
}
