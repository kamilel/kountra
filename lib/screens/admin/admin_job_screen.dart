import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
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
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/dialogs.dart';
import 'package:production_tracker/widgets/entry_tile.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart';
import 'package:production_tracker/widgets/label_value_row.dart';
import 'package:production_tracker/widgets/log_units_form.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/progress_ring.dart';
import 'package:production_tracker/widgets/search_picker.dart';
import 'package:production_tracker/widgets/status_pill.dart';
import 'package:production_tracker/widgets/switch_title.dart';
import 'package:production_tracker/widgets/week_fill_sheet.dart';

/// Admin job screen: a big progress ring with the key facts, the
/// progress-to-deadline chart, products as ring tiles, workers as bars,
/// and (collapsed) entries with corrections. Edit and Close/Reopen.
class AdminJobScreen extends StatefulWidget {
  const AdminJobScreen({super.key, required this.jobId});

  final String jobId;

  @override
  State<AdminJobScreen> createState() => _AdminJobScreenState();
}

class _AdminJobScreenState extends State<AdminJobScreen> {
  static const _pageSize = 20;

  late final AppServices _services;
  late final AsyncController<AdminJobDetail?> _controller;
  int _entryLimit = _pageSize;
  bool _entriesExpanded = false;
  bool _logExpanded = false; // "Log for a worker" starts collapsed
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _controller = AsyncController(
      fetch: () => _services.repository.adminJobDetail(jobId: widget.jobId, entryLimit: _entryLimit),
      refreshOn: _services.repository,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ---------------- actions ----------------

  Future<void> _run(Future<void> Function() action, String successMessage) async {
    final s = AppStrings.of(context);
    setState(() => _busy = true);
    String message;
    try {
      await action();
      message = successMessage;
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message);
  }

  Future<void> _toggleOpen(AdminJobDetail job) async {
    final s = AppStrings.of(context);
    final ok = await confirmDialog(
      context,
      title: job.isOpen ? s.closeJob : s.reopenJob,
      message: job.isOpen ? s.closeJobConfirm : s.reopenJobConfirm,
      confirmLabel: job.isOpen ? s.closeJob : s.reopenJob,
      destructive: job.isOpen,
    );
    if (!ok || !mounted) return;
    await _run(() => _services.repository.setJobOpen(job.jobId, open: !job.isOpen), s.saved);
  }

  Future<void> _correct(EntryView entry) async {
    final s = AppStrings.of(context);
    final quantity = await editQuantityDialog(context, title: s.correctEntry, initial: entry.quantity, hint: s.correctionHint);
    if (quantity == null || quantity == entry.quantity || !mounted) return;
    await _run(() => _services.repository.correctEntry(entryId: entry.id, newQuantity: quantity), s.entryCorrected);
  }

  Future<void> _remove(EntryView entry) async {
    final s = AppStrings.of(context);
    final ok = await confirmDialog(
      context,
      title: s.removeEntry,
      message: s.removeEntryConfirm(entry.quantity, entry.productName, entry.workerName),
      confirmLabel: s.remove,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(() => _services.repository.correctEntry(entryId: entry.id, newQuantity: 0), s.entryCorrected);
  }

  void _showMore() {
    _entryLimit += _pageSize;
    _controller.load();
  }

  // ---------------- layout ----------------

  Future<void> _switchJob() async {
    final s = AppStrings.of(context);
    final jobs = await _services.repository.adminJobs();
    if (!mounted) return;
    final picked = await showJobPicker(context, jobs: jobs.all, currentJobId: widget.jobId, title: s.switchJob);
    if (!mounted) return;
    if (picked != null && picked.isNotEmpty && picked != widget.jobId) context.switchToJob(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      actions: [
        RoundIconButton(
          icon: Icons.edit_outlined,
          tooltip: s.editJob,
          onPressed: () => context.openEdit(),
        ),
      ],
      body: AsyncView<AdminJobDetail?>(
        controller: _controller,
        builder: (context, job) => job == null ? Center(child: Text(s.jobNotFound)) : _content(context, job, s),
      ),
    );
  }

  Widget _content(BuildContext context, AdminJobDetail job, AppStrings s) {
    final f = job.forecast;
    final days = daysBetween(DateTime.now(), job.deadline);
    final totalCents = job.workers.fold<int>(0, (sum, w) => sum + (w.amountCents > 0 ? w.amountCents : 0));

    return DetailScroll(
      children: [
        // Tap the name to jump to another job (same as on the worker side).
        SwitchTitle(title: job.name, hint: s.switchJob, onTap: _switchJob),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: job.isOpen
              ? StatusPill(status: f.status)
              : TagPill(
                  icon: Icons.lock_outline,
                  label: s.closedOn(job.closedAt ?? job.deadline),
                  color: AppColors.dark,
                  background: AppColors.neutralSoft,
                ),
        ),
        gap,
        // ---- hero: big ring + key facts ----
        AppCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ring = ProgressRing(
                value: f.progress,
                size: 120,
                stroke: 12,
                color: AppColors.accent,
                center: Text(s.percent(f.progress), style: AppText.display.copyWith(fontSize: 28)),
              );
              final facts = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (job.isOpen) ...[
                    LabelValueRow(
                      label: s.deadline,
                      value: s.daysLeft(days),
                      valueStyle: AppText.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: days < 0 ? AppColors.danger : AppColors.dark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    LabelValueRow(
                      label: s.expectedFinish,
                      value: f.expectedFinish == null ? '–' : s.date(f.expectedFinish!),
                      valueStyle: AppText.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                  ],
                  LabelValueRow(
                    label: s.totalUnits,
                    value: s.number(job.totalUnits),
                    valueStyle: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  LabelValueRow(
                    label: s.totalPayout,
                    value: s.money(job.totalPayoutCents),
                    valueStyle: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              );
              return constraints.maxWidth >= 320
                  ? Row(children: [ring, const SizedBox(width: 20), Expanded(child: facts)])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Center(child: ring), gap, facts]);
            },
          ),
        ),
        gap,
        // ---- chart (no heading: the legend explains it) ----
        AppCard(
          child: JobProgressChart(series: job.series, startDate: job.startDate, deadline: job.deadline, forecast: f),
        ),
        gap,
        // ---- products as ring tiles ----
        _productTiles(job, s),
        gap,
        // ---- workers as bars ----
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.tabWorkers),
              const SizedBox(height: 8),
              // Each worker's SHARE of this job's output value (bars add up to
              // 100 %), not "compared with the top worker" - in one job that
              // made two near-equal workers both look finished.
              BarList(
                emptyText: s.noEntries,
                scale: BarScale.ofTotal,
                onTap: (item) => context.openWorker(item.id),
                items: [
                  for (final w in job.workers)
                    BarItem(
                      id: w.id,
                      label: w.label,
                      value: w.amountCents,
                      valueText: s.money(w.amountCents),
                      note: s.unitsAndShare(w.units, totalCents <= 0 ? 0 : w.amountCents / totalCents),
                    ),
                ],
              ),
            ],
          ),
        ),
        gap,
        // ---- entries (collapsed by default) ----
        CollapsibleCard(
          title: s.allEntries,
          count: job.entryCount, // all entries, not only the loaded page
          expanded: _entriesExpanded,
          onChanged: (v) => _entriesExpanded = v,
          children: [
            if (job.entries.isEmpty) Text(s.noEntries, style: AppText.small),
            for (final e in job.entries)
              EntryTile(
                entry: e,
                onCorrect: _busy ? null : () => _correct(e),
                onRemove: _busy ? null : () => _remove(e),
              ),
            if (job.hasMoreEntries) TextButton(onPressed: _showMore, child: Text(s.showMore)),
            const SizedBox(height: 4),
            Text(s.correctionHint, style: AppText.small),
          ],
        ),
        // ---- the admin logs for a worker (collapsed by default): the same
        //      form and fill sheet the workers use, plus a worker choice ----
        if (job.workers.isNotEmpty) ...[
          gap,
          CollapsibleCard(
            title: s.logForWorker,
            expanded: _logExpanded,
            onChanged: (v) => _logExpanded = v,
            children: [_AdminLogCard(job: job, services: _services)],
          ),
        ],
        gap,
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _toggleOpen(job),
          icon: Icon(job.isOpen ? Icons.lock_outline : Icons.lock_open_outlined),
          label: Text(job.isOpen ? s.closeJob : s.reopenJob),
        ),
      ],
    );
  }

  /// Products as tiles, two per row (one per row on narrow screens).
  Widget _productTiles(AdminJobDetail job, AppStrings s) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final columns = constraints.maxWidth >= 320 ? 2 : 1;
        final tileWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final p in job.products)
              SizedBox(
                width: tileWidth,
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  onTap: () => context.openProduct(p.productId),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProgressRing(
                        value: p.target <= 0 ? 0 : math.min(1.0, p.produced / p.target),
                        size: 56,
                        center: Text(
                          s.percent(p.target <= 0 ? 0 : p.produced / p.target),
                          style: AppText.title.copyWith(fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                      Text(s.producedOfTarget(p.produced, p.target), style: AppText.small),
                      Text(s.perUnit(p.rateCents), style: AppText.small),
                      if (p.overTarget > 0) ...[
                        const SizedBox(height: 6),
                        TagPill(
                          icon: Icons.inventory_2_outlined,
                          label: s.overTarget(p.overTarget),
                          color: AppColors.accent,
                          background: AppColors.accentSoft,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// "Log for a worker": the admin picks a worker, then uses the exact same
/// log form and "fill from a week" sheet as workers do. The repository
/// knows it's an admin (from [createdBy]) and allows closed jobs and closed
/// payroll months; each entry records who typed it in.
class _AdminLogCard extends StatefulWidget {
  const _AdminLogCard({required this.job, required this.services});

  final AdminJobDetail job;
  final AppServices services;

  @override
  State<_AdminLogCard> createState() => _AdminLogCardState();
}

class _AdminLogCardState extends State<_AdminLogCard> {
  late String _workerId = widget.job.workers.first.id;

  String get _adminId => widget.services.session.currentUser!.id;

  Future<RuleViolation?> _log(String productId, int quantity, DateTime workDate) async {
    final s = AppStrings.of(context);
    try {
      await widget.services.repository.logUnits(
        jobId: widget.job.jobId,
        productId: productId,
        workerId: _workerId,
        quantity: quantity,
        workDate: workDate,
        createdBy: _adminId,
      );
      if (mounted) showToast(context, '${s.saved} · ${s.dayLabel(workDate)}');
      return null;
    } on RuleException catch (e) {
      return e.violation;
    } catch (_) {
      return RuleViolation.unknown;
    }
  }

  Future<void> _fill() async {
    final s = AppStrings.of(context);
    final result = await showWeekFillSheet(
      context,
      jobId: widget.job.jobId,
      workerId: _workerId,
      actingUserId: _adminId,
    );
    if (result != null && mounted) showToast(context, s.filledDays(result.$2));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return LogUnitsForm(
      bare: true, // sits inside the collapsible "Log for a worker" card
      products: widget.job.products,
      earliestDay: widget.job.startDate, // admins: no payroll limit
      header: PickerField<String>(
        label: s.roleWorker,
        value: _workerId,
        sheetTitle: s.roleWorker,
        searchHint: s.searchWorkers,
        options: [for (final w in widget.job.workers) PickerOption(value: w.id, title: w.label)],
        onChanged: (id) => setState(() => _workerId = id),
      ),
      onSubmit: _log,
      onFill: _fill,
    );
  }
}
