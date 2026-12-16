import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// A form field that shows a date and opens a calendar when tapped.
/// Empty ([value] == null) it looks like the other empty fields: the label
/// sits inside; after choosing, the label moves up like on a text field.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _clamp(value ?? DateTime.now()),
          firstDate: firstDate,
          lastDate: lastDate,
          initialEntryMode: DatePickerEntryMode.calendarOnly, // no keyboard
          confirmText: s.ok,
          cancelText: s.cancel,
        );
        if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
      },
      child: InputDecorator(
        decoration: AppTheme.input(label: label, icon: Icons.calendar_today_outlined),
        isEmpty: value == null,
        child: value == null ? null : Text(s.date(value!), style: AppText.body),
      ),
    );
  }

  DateTime _clamp(DateTime d) => d.isBefore(firstDate) ? firstDate : (d.isAfter(lastDate) ? lastDate : d);
}
