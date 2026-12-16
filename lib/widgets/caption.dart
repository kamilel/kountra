import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';

/// A small spaced-out uppercase label inside a card ("EARNED TODAY").
/// Used instead of big section headings.
///
/// Always ONE line: if a (translated) caption is too long it shrinks a
/// little instead of wrapping - otherwise the number under it would sit
/// lower than the number in the next column. Keep captions short.
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key, this.color});

  final String text;

  /// null = muted grey (or soft white on a gradient card).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown, // only ever shrinks, never grows
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text.toUpperCase(),
        style: AppText.caption.copyWith(
          color: color ?? (CardTone.isHero(context) ? AppColors.onHeroMuted : AppColors.muted),
        ),
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

/// One labelled number: caption above, big number below, optional note.
class LabelledNumber extends StatelessWidget {
  const LabelledNumber({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.big = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? note;
  final bool big;
  /// null = navy (or white on a gradient card).
  final Color? valueColor;

  TextStyle get _style => big ? AppText.display : AppText.number;

  @override
  Widget build(BuildContext context) {
    final hero = CardTone.isHero(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Caption(label),
        const SizedBox(height: 6),
        // Long numbers shrink to fit instead of overflowing. The box keeps
        // one fixed height (one line of the style), so cards side by side stay
        // equally tall even when one number had to shrink.
        SizedBox(
          height: _style.fontSize! * _style.height!,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: _style.copyWith(color: valueColor ?? (hero ? AppColors.onHero : AppColors.dark))),
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note!, style: hero ? AppText.small.copyWith(color: AppColors.onHeroMuted) : AppText.small),
        ],
      ],
    );
  }
}

/// Two numbers side by side in one card, divided by a thin line
/// ("TODAY  €12.40 | TOTAL  €320.10").
class SplitNumbers extends StatelessWidget {
  const SplitNumbers({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: VerticalDivider(
              width: 1,
              thickness: 1,
              color: CardTone.isHero(context) ? AppColors.onHeroTrack : AppColors.line,
            ),
          ),
          Expanded(child: right),
        ],
      ),
    );
  }
}
