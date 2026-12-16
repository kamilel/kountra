import 'package:flutter/material.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/caption.dart';

/// `NEXT DEADLINE / 6 days left / <note>` - the nearest deadline of the
/// open jobs. Red when it has passed. Used on both home screens: the worker
/// sees their own jobs (note = how many are open), the admin sees all jobs
/// (note = which job it is).
class NextDeadline extends StatelessWidget {
  const NextDeadline({super.key, required this.deadline, this.note});

  /// null = no open jobs ("–").
  final DateTime? deadline;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final days = deadline == null ? null : daysBetween(dateOnly(DateTime.now()), deadline!);
    return LabelledNumber(
      label: s.nextDeadline,
      value: days == null ? '–' : s.daysLeft(days),
      note: note,
      valueColor: days != null && days < 0 ? AppColors.danger : null,
    );
  }
}
