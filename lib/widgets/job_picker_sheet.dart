import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_sheet.dart';
import 'package:production_tracker/widgets/pill_chips.dart';
import 'package:production_tracker/widgets/progress_ring.dart';
import 'package:production_tracker/widgets/search_field.dart';

/// Opens a bottom sheet to pick a job (searchable). Returns the chosen job's
/// ID, or null if closed. With [allLabel], the first option is "All jobs",
/// returned as an empty string.
Future<String?> showJobPicker(
  BuildContext context, {
  required List<JobCardData> jobs,
  required String? currentJobId,
  required String title,
  String? allLabel,
}) {
  return showAppSheet<String>(
    context,
    builder: (context) => _JobPickerSheet(jobs: jobs, currentJobId: currentJobId, title: title, allLabel: allLabel),
  );
}

class _JobPickerSheet extends StatefulWidget {
  const _JobPickerSheet({required this.jobs, required this.currentJobId, required this.title, this.allLabel});

  final List<JobCardData> jobs;
  final String? currentJobId;
  final String title;
  final String? allLabel;

  @override
  State<_JobPickerSheet> createState() => _JobPickerSheetState();
}

class _JobPickerSheetState extends State<_JobPickerSheet> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final matches = widget.jobs.where((j) => matchesQuery(j.name, _search.text)).toList();
    final showAll = widget.allLabel != null && _search.text.trim().isEmpty;

    return AppSheetBody(
      title: widget.title,
      header: SearchField(controller: _search, hint: s.searchJobs),
      children: [
        if (showAll)
          SheetOption(
            title: widget.allLabel!,
            selected: widget.currentJobId == null || widget.currentJobId!.isEmpty,
            leading: const Icon(Icons.select_all, color: AppColors.dark),
            onTap: () => Navigator.of(context).pop(''),
          ),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(s.noMatches, style: AppText.small),
          ),
        for (final job in matches)
          SheetOption(
            title: job.name,
            subtitle: job.isOpen ? s.percentDone(job.progress) : s.closedOn(job.closedAt ?? job.deadline),
            selected: job.jobId == widget.currentJobId,
            leading: ProgressRing(value: job.isOpen ? job.progress : 1, size: 36, stroke: 4),
            onTap: () => Navigator.of(context).pop(job.jobId),
          ),
      ],
    );
  }
}

class SheetOption extends StatelessWidget {
  const SheetOption({super.key, required this.title, required this.selected, required this.leading, required this.onTap, this.subtitle});

  final String title;
  final String? subtitle;
  final bool selected;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: AppTheme.cardShape(14),
      tileColor: selected ? AppColors.accentSoft : null,
      leading: leading,
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: AppText.small),
      trailing: selected ? const Icon(Icons.check, color: AppColors.accent) : null,
      onTap: onTap,
    );
  }
}

/// A dropdown pill showing the chosen job ("All jobs ▾"); opens the job picker.
class JobSelectorPill extends StatelessWidget {
  const JobSelectorPill({
    super.key,
    required this.jobs,
    required this.selectedJobId,
    required this.onChanged,
  });

  final List<JobCardData> jobs;

  /// Empty string = all jobs.
  final String selectedJobId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final selected = jobs.where((j) => j.jobId == selectedJobId);
    return SelectorPill(
      icon: Icons.work_outline,
      label: selected.isEmpty ? s.allJobsShort : selected.first.name,
      onTap: () async {
        final picked = await showJobPicker(
          context,
          jobs: jobs,
          currentJobId: selectedJobId,
          title: s.job,
          allLabel: s.allJobs,
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}
