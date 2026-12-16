import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/charts.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart';
import 'package:production_tracker/widgets/list_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/period_picker.dart';

/// A worker's earnings: job ▾ and period ▾ dropdowns, then the same blocks
/// every time - a hero card (total, units, line chart per day), by product,
/// by job, and a collapsible day-by-day list. Only the numbers change with
/// the filters, never the layout.
///
/// Used on the worker's Earnings tab AND on the admin's worker screen, so both
/// always show exactly the same numbers. Place it inside a scrolling column.
class EarningsPanel extends StatefulWidget {
  const EarningsPanel({super.key, required this.workerId, this.belowChart});

  final String workerId;

  /// Optional extra block placed right under the chart card (the admin's
  /// worker screen puts the worker's assigned jobs there).
  final Widget? belowChart;

  @override
  State<EarningsPanel> createState() => _EarningsPanelState();
}

class _EarningsPanelState extends State<EarningsPanel> {
  static const _allJobs = '';

  late final AsyncController<JobsData> _jobs;
  late final AsyncController<EarningsData> _earnings;

  PeriodChoice _period = const PeriodChoice(PeriodPreset.thisMonth);
  String _jobId = _allJobs;
  bool _daysExpanded = false;

  @override
  void initState() {
    super.initState();
    final repository = AppScope.of(context).repository;
    _jobs = AsyncController(fetch: () => repository.workerJobs(widget.workerId), refreshOn: repository);
    _earnings = AsyncController(
      fetch: () => repository.workerEarnings(
        workerId: widget.workerId,
        period: _period.range,
        jobId: _jobId == _allJobs ? null : _jobId,
      ),
      refreshOn: repository,
    );
  }

  @override
  void dispose() {
    _jobs.dispose();
    _earnings.dispose();
    super.dispose();
  }

  void _setPeriod(PeriodChoice period) {
    setState(() => _period = period);
    _earnings.load();
  }

  void _setJob(String jobId) {
    setState(() => _jobId = jobId);
    _earnings.load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        AsyncView<EarningsData>(
          controller: _earnings,
          builder: (context, data) => _content(data, s),
        ),
      ],
    );
  }

  Widget _content(EarningsData data, AppStrings s) {
    final workedDays = data.byDay.where((d) => d.units != 0 || d.amountCents != 0).toList().reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- hero: total, units, line per day (gradient) ----
        AppCard(
          gradient: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabelledNumber(label: s.totalEarned, value: s.money(data.totalCents), big: true),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.onHeroTrack, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    s.unitsProducedCount(data.totalUnits),
                    style: AppText.small.copyWith(color: AppColors.onHero, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              DailyLineChart(days: data.byDay),
            ],
          ),
        ),
        if (widget.belowChart != null) ...[
          gap,
          widget.belowChart!,
        ],
        gap,
        // ---- by product / by job ----
        _rowsCard(s.byProduct, data.byProduct, Icons.inventory_2_outlined, s),
        gap,
        _rowsCard(s.byJob, data.byJob, Icons.work_outline, s),
        gap,
        // ---- by day (collapsed) ----
        CollapsibleCard(
          title: s.byDay,
          count: workedDays.length,
          expanded: _daysExpanded,
          onChanged: (v) => _daysExpanded = v,
          children: [
            if (workedDays.isEmpty) Text(s.noEntriesInPeriod, style: AppText.small),
            for (final d in workedDays)
              ListRow(
                title: s.longDate(d.date),
                subtitle: s.units(d.units),
                trailing: s.money(d.amountCents),
              ),
          ],
        ),
      ],
    );
  }

  Widget _rowsCard(String title, List<BreakdownRow> rows, IconData icon, AppStrings s) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Caption(title),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(s.noEntriesInPeriod, style: AppText.small),
            ),
          for (final row in rows)
            ListRow(icon: icon, title: row.label, subtitle: s.units(row.units), trailing: s.money(row.amountCents)),
        ],
      ),
    );
  }
}
