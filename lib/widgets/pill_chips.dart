import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// One pill-shaped choice. Selected = light blue with blue text (tonal).
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.accentSoft : AppColors.card,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.accent : AppColors.line, width: 1.5)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: selected ? AppColors.accent : AppColors.dark),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.accent : AppColors.dark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of pills where exactly one is selected. With [scroll], the pills
/// stay on one line and scroll sideways; otherwise they wrap to a new line.
class PillChips<T> extends StatelessWidget {
  const PillChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.scroll = false,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final option in options)
        Pill(label: option.$2, selected: option.$1 == selected, onTap: () => onSelected(option.$1)),
    ];
    if (!scroll) return Wrap(spacing: 8, runSpacing: 8, children: pills);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < pills.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            pills[i],
          ],
        ],
      ),
    );
  }
}

/// Several pills that can be on or off (e.g. assigning workers to a job).
class MultiPillChips<T> extends StatelessWidget {
  const MultiPillChips({super.key, required this.options, required this.selected, required this.onChanged});

  final List<(T, String)> options;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          Pill(
            label: option.$2,
            selected: selected.contains(option.$1),
            icon: selected.contains(option.$1) ? Icons.check : null,
            onTap: () {
              final next = {...selected};
              next.contains(option.$1) ? next.remove(option.$1) : next.add(option.$1);
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// A dropdown-style pill: icon, the current choice, and ▾. It fills the width
/// it is given (two of them share a row: job + period); a long choice is cut
/// off with "…". Tapping opens the matching picker.
class SelectorPill extends StatelessWidget {
  const SelectorPill({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.card,
        shape: const StadiumBorder(side: BorderSide(color: AppColors.line, width: 1.5)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.dark),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.expand_more, size: 18, color: AppColors.dark),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
