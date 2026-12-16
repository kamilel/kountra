import 'dart:async';

import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/entry_tile.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart';
import 'package:production_tracker/widgets/label_value_row.dart';
import 'package:production_tracker/widgets/log_units_form.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/progress_bar.dart';
import 'package:production_tracker/widgets/progress_ring.dart';
import 'package:production_tracker/widgets/switch_title.dart';
import 'package:production_tracker/widgets/week_fill_sheet.dart';

/// One job, from the worker's side:
/// name (tap to switch job) -> log form -> earnings -> progress -> entries.
/// After logging, an Undo banner shows for 5 seconds (and disappears when
/// leaving the screen). Workers can't edit or delete entries otherwise.
class WorkerJobScreen extends StatefulWidget {
  const WorkerJobScreen({super.key, required this.jobId});

  /// The screen receives only an ID (from the address `/w/jobs/<id>`)
  /// and loads everything else itself.
  final String jobId;

  @override
  State<WorkerJobScreen> createState() => _WorkerJobScreenState();
}

class _Banner {
  const _Banner(this.message, {this.undoEntryId, this.undoBatchId});

  final String message;
  final String? undoEntryId; // set: the banner offers Undo for this entry
  final String? undoBatchId; // set: Undo for a whole "fill from a week" batch

  bool get canUndo => undoEntryId != null || undoBatchId != null;
}

class _WorkerJobScreenState extends State<WorkerJobScreen> {
  static const _pageSize = 20;

  late final AppServices _services;
  late final String _userId;
  late final AsyncController<WorkerJobDetail?> _controller;
  int _entryLimit = _pageSize;
  bool _entriesExpanded = false; // collapsed by default

  _Banner? _banner;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _userId = _services.session.currentUser!.id;
    _controller = AsyncController(
      // Reads widget.jobId at fetch time, so it always loads the current job.
      fetch: () => _services.repository.workerJobDetail(jobId: widget.jobId, workerId: _userId, entryLimit: _entryLimit),
      refreshOn: _services.repository,
    );
  }

  @override
  void didUpdateWidget(WorkerJobScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Safety net: if this screen is reused for another job, start over.
    // (The router also gives each job its own key, so normally a new screen is built.)
    if (oldWidget.jobId != widget.jobId) {
      _entryLimit = _pageSize;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _hideBanner();
        _controller.load();
      });
    }
  }

  @override
  void dispose() {
    _bannerTimer?.cancel(); // leaving the screen removes the banner with it
    _controller.dispose();
    super.dispose();
  }

  // ---------------- banner ----------------

  void _showBanner(_Banner banner, Duration duration) {
    _bannerTimer?.cancel();
    setState(() => _banner = banner);
    _bannerTimer = Timer(duration, _hideBanner);
  }

  void _hideBanner() {
    _bannerTimer?.cancel();
    if (mounted && _banner != null) setState(() => _banner = null);
  }

  // ---------------- actions ----------------

  /// Saves an entry and offers Undo. Returns null on success, or the broken rule.
  Future<RuleViolation?> _log(WorkerJobDetail job, String productId, int quantity, DateTime workDate) async {
    final s = AppStrings.of(context);
    final productName = job.products.firstWhere((p) => p.productId == productId).name;
    try {
      final entry = await _services.repository.logUnits(
        jobId: job.jobId,
        productId: productId,
        workerId: _userId,
        quantity: quantity,
        workDate: workDate,
      );
      if (mounted) {
        final logged = s.loggedMessage(quantity, productName, entry.amountCents);
        _showBanner(
          _Banner(
            // Say which day when it isn't today, so a wrong day is noticed at once.
            isSameDay(workDate, DateTime.now()) ? logged : '$logged · ${s.dayLabel(workDate)}',
            undoEntryId: entry.id,
          ),
          undoVisibleFor,
        );
      }
      return null;
    } on RuleException catch (e) {
      return e.violation;
    } catch (_) {
      return RuleViolation.unknown;
    }
  }

  /// "Fill from a week": opens the sheet; after filling, offers Undo for the batch.
  Future<void> _fill() async {
    final s = AppStrings.of(context);
    final result = await showWeekFillSheet(context, jobId: widget.jobId, workerId: _userId, actingUserId: _userId);
    if (result == null || !mounted) return;
    final (batchId, days) = result;
    _showBanner(_Banner(s.filledDays(days), undoBatchId: batchId), undoVisibleFor);
  }

  Future<void> _undo(_Banner banner) async {
    final s = AppStrings.of(context);
    _hideBanner();
    String message;
    try {
      if (banner.undoBatchId != null) {
        await _services.repository.undoBatch(batchId: banner.undoBatchId!, actingUserId: _userId);
      } else {
        await _services.repository.undoEntry(entryId: banner.undoEntryId!, workerId: _userId);
      }
      message = s.entryUndone;
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (mounted) _showBanner(_Banner(message), const Duration(seconds: 3));
  }

  Future<void> _switchJob() async {
    final s = AppStrings.of(context);
    final jobs = await _services.repository.workerJobs(_userId);
    if (!mounted) return;
    final picked = await showJobPicker(context, jobs: jobs.all, currentJobId: widget.jobId, title: s.switchJob);
    if (!mounted) return;
    if (picked != null && picked.isNotEmpty && picked != widget.jobId) context.switchToJob(picked);
  }

  void _showMore() {
    _entryLimit += _pageSize;
    _controller.load();
  }

  // ---------------- layout ----------------

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      body: AsyncView<WorkerJobDetail?>(
        controller: _controller,
        builder: (context, job) => job == null ? Center(child: Text(s.jobNotFound)) : _content(context, job, s),
      ),
      overlay: Positioned(
        left: 16,
        right: 16,
        bottom: 16,
        child: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _banner == null
                ? const SizedBox.shrink()
                : FeedbackBanner(
                    key: ValueKey(_banner),
                    message: _banner!.message,
                    actionLabel: _banner!.canUndo ? s.undo : null,
                    onAction: _banner!.canUndo ? () => _undo(_banner!) : null,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, WorkerJobDetail job, AppStrings s) {
    return DetailScroll(
      children: [
        // ---- name: tap to switch job ----
        SwitchTitle(title: job.name, hint: s.switchJob, onTap: _switchJob),
        gap,
        if (job.isOpen)
          LogUnitsForm(
            products: job.products,
            earliestDay: job.earliestWorkDate,
            onSubmit: (productId, quantity, workDate) => _log(job, productId, quantity, workDate),
            onFill: _fill,
          )
        else
          AppCard(
            color: AppColors.neutralSoft,
            shadow: false,
            child: Row(
              children: [
                const Icon(Icons.lock_outline, color: AppColors.dark),
                const SizedBox(width: 12),
                Expanded(child: Text(s.jobClosedNote, style: AppText.body)),
              ],
            ),
          ),
        gap,
        // ---- earnings: two numbers in one card ----
        AppCard(
          color: AppColors.accentSoft,
          shadow: false,
          child: SplitNumbers(
            left: LabelledNumber(label: s.earnedToday, value: s.money(job.earnedTodayCents)),
            right: LabelledNumber(label: s.earnedOnJobTotal, value: s.money(job.earnedTotalCents)),
          ),
        ),
        gap,
        _progressCard(job, s),
        gap,
        CollapsibleCard(
          title: s.recentEntries,
          count: job.entryCount, // all entries, not only the loaded page
          expanded: _entriesExpanded,
          onChanged: (v) => _entriesExpanded = v,
          children: [
            if (job.entries.isEmpty) Text(s.noEntries, style: AppText.small),
            for (final e in job.entries) EntryTile(entry: e),
            if (job.hasMoreEntries) TextButton(onPressed: _showMore, child: Text(s.showMore)),
          ],
        ),
        if (job.isOpen) ...[
          gapSmall,
          Text(s.correctionsNote, style: AppText.small),
        ],
      ],
    );
  }

  Widget _progressCard(WorkerJobDetail job, AppStrings s) {
    final days = daysBetween(DateTime.now(), job.deadline);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProgressRing(
                value: job.progress,
                size: 84,
                stroke: 9,
                center: Text(s.percent(job.progress), style: AppText.number.copyWith(fontSize: 20)),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Caption(s.progress),
                    const SizedBox(height: 4),
                    Text(
                      job.isOpen ? s.daysLeft(days) : s.closedOn(job.closedAt ?? job.deadline),
                      style: AppText.title.copyWith(color: job.isOpen && days < 0 ? AppColors.danger : AppColors.dark),
                    ),
                    Text('${s.deadline}: ${s.date(job.deadline)}', style: AppText.small),
                  ],
                ),
              ),
            ],
          ),
          for (final p in job.products) ...[
            const SizedBox(height: 18),
            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ProgressBar(value: p.target <= 0 ? 0 : p.produced / p.target),
            const SizedBox(height: 6),
            LabelValueRow(label: '${s.you}: ${s.units(p.mine)}', value: s.producedOfTarget(p.produced, p.target)),
          ],
        ],
      ),
    );
  }
}
