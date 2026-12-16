import 'package:flutter/material.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// This week as a row of day circles: solid blue = the chosen day,
/// light blue = worked, light grey = no work / still ahead, and a blue ring
/// marks today when another day is chosen. A small letter above names the day.
///
/// With [onSelect], the days from Monday to today can be tapped (to show that
/// day's earnings); days still ahead can't.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.days, this.selected, this.onSelect});

  /// Monday to Sunday of the current week.
  final List<DayTotal> days;

  /// The chosen day (default: today).
  final DateTime? selected;
  final ValueChanged<DateTime>? onSelect;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final today = dateOnly(DateTime.now());
    final chosen = dateOnly(selected ?? today);
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: Semantics(
              label: '${s.date(day.date)}: ${s.money(day.amountCents)}',
              selected: isSameDay(day.date, chosen),
              button: onSelect != null && !day.date.isAfter(today),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelect == null || day.date.isAfter(today) ? null : () => onSelect!(dateOnly(day.date)),
                child: Column(
                  children: [
                    Text(s.weekdayInitial(day.date), style: AppText.caption),
                    const SizedBox(height: 6),
                    _DayCircle(
                      day: day.date.day,
                      worked: day.units > 0,
                      isSelected: isSameDay(day.date, chosen),
                      isToday: isSameDay(day.date, today),
                      isFuture: day.date.isAfter(today),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayCircle extends StatelessWidget {
  const _DayCircle({
    required this.day,
    required this.worked,
    required this.isSelected,
    required this.isToday,
    required this.isFuture,
  });

  final int day;
  final bool worked;
  final bool isSelected;
  final bool isToday;
  final bool isFuture;

  @override
  Widget build(BuildContext context) {
    final Color fill;
    final Color text;
    if (isSelected) {
      fill = AppColors.accent;
      text = Colors.white;
    } else if (worked) {
      fill = AppColors.accentSoft; // light blue = worked
      text = AppColors.accent;
    } else {
      fill = isFuture ? AppColors.neutralSoft : AppColors.line;
      text = AppColors.muted;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // Circles shrink on narrow screens so 7 always fit.
        final size = constraints.maxWidth.clamp(28.0, 42.0) - 2;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            // Today keeps a ring while another day is chosen.
            border: isToday && !isSelected ? Border.all(color: AppColors.accent, width: 2) : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text('$day', style: AppText.small.copyWith(color: text, fontWeight: FontWeight.w700)),
            ),
          ),
        );
      },
    );
  }
}
