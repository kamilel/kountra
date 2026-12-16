import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/bar_list.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/charts.dart';
import 'package:production_tracker/widgets/job_card.dart';
import 'package:production_tracker/widgets/next_deadline.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/period_picker.dart';

/// Admin Home: "how is the whole workshop doing?"
///
/// - a callout pill when something needs attention (opens the list);
/// - job ▾ and period ▾ dropdowns (this month by default);
/// - units and payout for the period;
/// - open jobs by status (donut) and as a sideways row of tiles - these are
///   the CURRENT state, so the period doesn't change them;
/// - output by worker for the period, as ranked bars (↓ marks a pace drop).
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  static const _allJobs = '';

  late final AsyncController<JobsData> _jobs;
  late final AsyncController<AdminDashboardData> _dashboard;
  late final String _firstName;

  PeriodChoice _period = const PeriodChoice(PeriodPreset.thisMonth);
  String _jobId = _allJobs;

  @override
  void initState() {
    super.initState();
    final services = AppScope.of(context);
    final repository = services.repository;
    _firstName = services.session.currentUser!.firstName;
    _jobs = AsyncController(fetch: repository.adminJobs, refreshOn: repository);
    _dashboard = AsyncController(
      fetch: () => repository.adminDashboard(period: _period.range, jobId: _jobId == _allJobs ? null : _jobId),
      refreshOn: repository,
    );
  }

  @override
  void dispose() {
    _jobs.dispose();
    _dashboard.dispose();
    super.dispose();
  }

  void _setPeriod(PeriodChoice period) {
    setState(() => _period = period);
    _dashboard.load();
  }

  void _setJob(String jobId) {
    setState(() => _jobId = jobId);
    _dashboard.load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return TabPage(
      // Pull-to-refresh downloads the latest data; this screen then redraws by itself.
      onRefresh: AppScope.of(context).repository.refresh,
      children: [
        Text(s.longDate(DateTime.now()), style: AppText.small),
        const SizedBox(height: 2),
        Text(s.hello(_firstName), style: AppText.headline),
        gap,
        // Job ▾ and period ▾ side by side.
        ListenableBuilder(
          listenable: _jobs,
          builder: (context, _) {
            final state = _jobs.state;
            final jobs = state is Loaded<JobsData> ? state.data.all : const <JobCardData>[];
            return FilterRow(
              job: JobSelectorPill(jobs: jobs, selectedJobId: _jobId, onChanged: _setJob),
              period: PeriodSelectorPill(value: _period, onChanged: _setPeriod),
            );
          },
        ),
        gap,
        AsyncView<AdminDashboardData>(
          controller: _dashboard,
          builder: (context, data) => _content(context, data, s),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, AdminDashboardData data, AppStrings s) {
    final counts = <ForecastStatus, int>{};
    for (final job in data.orderStatus) {
      final status = job.forecastStatus ?? ForecastStatus.noData;
      counts[status] = (counts[status] ?? 0) + 1;
    }
    // Nearest deadline among open jobs (overdue ones come first).
    final open = data.orderStatus.where((j) => j.isOpen).toList()..sort((a, b) => a.deadline.compareTo(b.deadline));
    final nearest = open.isEmpty ? null : open.first;
    final slowedDown = {
      for (final a in data.alerts)
        if (a.kind == AlertKind.paceDrop) a.workerId!,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- period numbers: two blue gradient cards side by side. Both
        // are exactly as tall as their content (and equal: LabelledNumber
        // keeps one height even when a long number shrinks to fit) ----
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppCard(
                gradient: true,
                child: LabelledNumber(label: s.payout, value: s.money(data.payoutCents), big: true),
              ),
            ),
            const SizedBox(width: kGap),
            Expanded(
              child: AppCard(
                gradient: true,
                child: LabelledNumber(label: s.unitsProduced, value: s.number(data.unitsProduced), big: true),
              ),
            ),
          ],
        ),
        gap,
        // ---- open jobs: donut + sideways tiles (current status) ----
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.openJobs),
              const SizedBox(height: 16),
              StatusDonut(counts: counts, centerLabel: s.openShort),
            ],
          ),
        ),
        gap,
        // ---- next deadline: its own small card; tap opens that job ----
        AppCard(
          onTap: nearest == null ? null : () => context.openJob(nearest.jobId),
          child: Row(
            children: [
              Expanded(child: NextDeadline(deadline: nearest?.deadline, note: nearest?.name)),
              if (nearest != null) const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
        gap,
        JobCarousel(
          jobs: data.orderStatus,
          emptyText: s.noOpenJobs,
          onOpen: (job) => context.openJob(job.jobId),
        ),
        gap,
        // ---- output by worker (period) ----
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.outputByWorker),
              const SizedBox(height: 8),
              BarList(
                emptyText: s.noEntriesInPeriod,
                flagTooltip: s.paceDropTooltip,
                onTap: (item) => context.openWorker(item.id),
                items: [
                  for (final w in data.workers)
                    BarItem(
                      id: w.id,
                      label: w.label,
                      value: w.amountCents,
                      valueText: s.money(w.amountCents),
                      note: s.units(w.units),
                      flagged: slowedDown.contains(w.id),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
