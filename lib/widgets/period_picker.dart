import 'package:flutter/material.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_sheet.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart';
import 'package:production_tracker/widgets/pill_chips.dart';

/// The chosen period: a preset, plus the dates when the preset is "custom".
class PeriodChoice {
  const PeriodChoice(this.preset, [this.custom]);

  final PeriodPreset preset;
  final DateRange? custom;

  DateRange get range => rangeForPreset(preset, DateTime.now(), custom: custom);
}

/// A dropdown pill showing the chosen period ("This month ▾"). Tapping opens
/// a short list: Today, This week, This month, Last month, Custom dates.
/// "Custom dates" then opens a date-range picker (the pill shows the dates);
/// cancelling keeps the previous choice.
class PeriodSelectorPill extends StatelessWidget {
  const PeriodSelectorPill({super.key, required this.value, required this.onChanged});

  final PeriodChoice value;
  final ValueChanged<PeriodChoice> onChanged;

  String _label(AppStrings s, PeriodPreset p) =>
      p == PeriodPreset.custom && value.custom != null ? s.rangeLabel(value.custom!) : s.periodLabel(p);

  Future<void> _open(BuildContext context) async {
    final s = AppStrings.of(context);
    final preset = await showAppSheet<PeriodPreset>(
      context,
      builder: (context) => AppSheetBody(
        title: s.period,
        children: [
          for (final p in PeriodPreset.values)
            SheetOption(
              title: _label(s, p),
              selected: p == value.preset,
              leading: Icon(
                p == PeriodPreset.custom ? Icons.date_range_outlined : Icons.calendar_today_outlined,
                color: AppColors.dark,
              ),
              onTap: () => Navigator.of(context).pop(p),
            ),
        ],
      ),
    );
    if (preset == null || !context.mounted) return; // closed: keep the previous period
    if (preset != PeriodPreset.custom) {
      onChanged(PeriodChoice(preset));
      return;
    }
    await _pickDates(context);
  }

  Future<void> _pickDates(BuildContext context) async {
    final s = AppStrings.of(context);
    final today = dateOnly(DateTime.now());
    final current = value.range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 2, today.month, today.day),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: current.start.isAfter(today) ? today : current.start,
        end: current.lastDay.isAfter(today) ? today : current.lastDay,
      ),
      // Pick on the calendar only - typing dates on a phone is awkward
      // (and brought up a letter keyboard).
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      // Our own button texts: Flutter's built-in Lithuanian ones mix
      // "GERAI" (capitals) with "Atšaukti".
      saveText: s.save,
      confirmText: s.ok,
      cancelText: s.cancel,
    );
    if (picked == null) return; // cancelled: keep the previous period
    onChanged(PeriodChoice(
      PeriodPreset.custom,
      DateRange(
        DateTime(picked.start.year, picked.start.month, picked.start.day),
        DateTime(picked.end.year, picked.end.month, picked.end.day + 1),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return SelectorPill(
      icon: Icons.calendar_today_outlined,
      label: _label(s, value.preset),
      onTap: () => _open(context),
    );
  }
}

/// The filter row used on dashboards and earnings: job ▾ and period ▾,
/// side by side, sharing the screen width equally.
class FilterRow extends StatelessWidget {
  const FilterRow({super.key, required this.job, required this.period});

  final Widget job;
  final Widget period;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: job),
        const SizedBox(width: 8),
        Expanded(child: period),
      ],
    );
  }
}
