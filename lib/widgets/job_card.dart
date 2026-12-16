import 'package:flutter/material.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/progress_ring.dart';
import 'package:production_tracker/widgets/status_pill.dart';

/// The percent in the middle of a job's ring, or a check mark when closed.
Widget _ringCenter(JobCardData job, AppStrings s) => job.isOpen
    ? Text(s.percent(job.progress), style: AppText.title.copyWith(fontSize: 14))
    : const Icon(Icons.check, color: AppColors.dark);

/// A job in a vertical list: progress ring, name, deadline line,
/// status (admin) and over-target tag.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, this.onTap});

  final JobCardData job;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final days = daysBetween(DateTime.now(), job.deadline);
    final lines = <String>[
      if (job.isOpen) ...[
        '${s.daysLeft(days)} · ${s.date(job.deadline)}',
        if (job.expectedFinish != null) '${s.expectedFinish}: ${s.date(job.expectedFinish!)}',
      ] else ...[
        s.closedOn(job.closedAt ?? job.deadline),
        '${s.units(job.myUnits)} · ${s.money(job.myEarnedCents)}',
      ],
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: kGap),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            ProgressRing(
              value: job.isOpen ? job.progress : 1,
              size: 56,
              color: job.isOpen ? AppColors.accent : AppColors.muted,
              center: _ringCenter(job, s),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
                  const SizedBox(height: 2),
                  for (final line in lines)
                    Text(
                      line,
                      style: AppText.small.copyWith(color: job.isOpen && days < 0 ? AppColors.danger : AppColors.muted),
                    ),
                  if ((job.isOpen && job.forecastStatus != null) || job.overTarget > 0) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (job.isOpen && job.forecastStatus != null) StatusPill(status: job.forecastStatus!),
                        if (job.overTarget > 0) _OverTargetTag(over: job.overTarget),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// A job as a tile in a horizontal row (carousel): ring, status, name, deadline.
class JobTile extends StatelessWidget {
  const JobTile({super.key, required this.job, this.onTap, this.width = 210});

  final JobCardData job;
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final days = daysBetween(DateTime.now(), job.deadline);
    return SizedBox(
      width: width,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProgressRing(value: job.progress, size: 64, stroke: 7, center: _ringCenter(job, s)),
            const SizedBox(height: 14),
            // The name always takes TWO lines of space (an invisible 2-line
            // text underneath sets the height), so everything below lines up
            // across tiles whether the name is short or wraps.
            Stack(
              children: [
                const ExcludeSemantics(child: Opacity(opacity: 0, child: Text('\n', style: AppText.title))),
                Text(job.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              s.daysLeft(days),
              style: AppText.small.copyWith(color: days < 0 ? AppColors.danger : AppColors.muted),
            ),
            if (job.expectedFinish != null)
              Text('${s.expectedFinish}: ${s.date(job.expectedFinish!)}', style: AppText.small),
            if (job.forecastStatus != null || job.overTarget > 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (job.forecastStatus != null) StatusPill(status: job.forecastStatus!),
                  if (job.overTarget > 0) _OverTargetTag(over: job.overTarget),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A horizontal, sideways-scrolling row of job tiles.
class JobCarousel extends StatelessWidget {
  const JobCarousel({super.key, required this.jobs, required this.onOpen, required this.emptyText});

  final List<JobCardData> jobs;
  final ValueChanged<JobCardData> onOpen;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) return AppCard(child: Text(emptyText, style: AppText.small));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none, // let shadows show past the edges
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < jobs.length; i++) ...[
              if (i > 0) const SizedBox(width: kGap),
              JobTile(job: jobs[i], onTap: () => onOpen(jobs[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class _OverTargetTag extends StatelessWidget {
  const _OverTargetTag({required this.over});

  final int over;

  @override
  Widget build(BuildContext context) {
    return TagPill(
      icon: Icons.inventory_2_outlined,
      label: AppStrings.of(context).overTarget(over),
      color: AppColors.accent,
      background: AppColors.accentSoft,
    );
  }
}
