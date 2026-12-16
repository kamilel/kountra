import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/pace_analysis.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/dialogs.dart';
import 'package:production_tracker/widgets/earnings_panel.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/job_card.dart';
import 'package:production_tracker/widgets/label_value_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/search_picker.dart';
import 'package:production_tracker/widgets/switch_title.dart';
import 'package:production_tracker/widgets/status_pill.dart';

/// Admin view of one person: who they are, their pace (last 5 working days
/// vs usual), assigned jobs, and earnings - the same panel the worker sees,
/// so the numbers always match.
class WorkerAdminScreen extends StatefulWidget {
  const WorkerAdminScreen({super.key, required this.personId});

  final String personId;

  @override
  State<WorkerAdminScreen> createState() => _WorkerAdminScreenState();
}

class _WorkerAdminScreenState extends State<WorkerAdminScreen> {
  late final AppServices _services;
  late final AsyncController<WorkerAdminDetail?> _controller;
  bool _busy = false;
  bool _jobsExpanded = false; // kept here, so reloading the earnings doesn't fold it

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _controller = AsyncController(
      fetch: () => _services.repository.workerAdminDetail(widget.personId),
      refreshOn: _services.repository,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleActive(Person person) async {
    final s = AppStrings.of(context);
    final deactivating = person.active;
    if (deactivating) {
      final ok = await confirmDialog(
        context,
        title: s.deactivate,
        message: s.deactivateConfirm,
        confirmLabel: s.deactivate,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    String message = s.saved;
    try {
      await _services.repository.setPersonActive(
        person.id,
        active: !deactivating,
        actingAdminId: _services.session.currentUser!.id,
      );
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message);
  }

  Future<void> _switchWorker() async {
    final s = AppStrings.of(context);
    final rows = await _services.repository.adminWorkers();
    if (!mounted) return;
    final picked = await showSearchPicker<String>(
      context,
      title: s.switchWorker,
      searchHint: s.searchWorkers,
      selected: widget.personId,
      options: [
        for (final r in rows)
          PickerOption(
            value: r.person.id,
            title: r.person.fullName,
            subtitle: [
              if (r.person.role == Role.admin) s.roleAdmin else s.openJobCount(r.openJobCount),
              if (!r.person.active) s.inactiveLabel,
            ].join(' · '),
          ),
      ],
    );
    if (!mounted) return;
    if (picked != null && picked != widget.personId) context.switchToWorker(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      actions: [
        RoundIconButton(
          icon: Icons.edit_outlined,
          tooltip: s.editWorker,
          onPressed: () => context.openEdit(),
        ),
      ],
      body: AsyncView<WorkerAdminDetail?>(
        controller: _controller,
        builder: (context, detail) => detail == null ? Center(child: Text(s.notFound)) : _content(context, detail, s),
      ),
    );
  }

  Widget _content(BuildContext context, WorkerAdminDetail detail, AppStrings s) {
    final person = detail.person;
    final isWorker = person.role == Role.worker;
    final isSelf = person.id == _services.session.currentUser?.id;

    return DetailScroll(
      children: [
        // ---- person ----
        Row(
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
              child: Text(person.initials, style: AppText.headline.copyWith(fontSize: 22, color: AppColors.accent)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchTitle(
                    title: person.fullName,
                    hint: s.switchWorker,
                    onTap: _switchWorker,
                    style: AppText.headline.copyWith(fontSize: 22),
                  ),
                  Text(
                    [s.roleLabel(person.role), person.username, if (person.phone.isNotEmpty) person.phone].join(' · '),
                    style: AppText.small,
                  ),
                  if (!person.active) ...[
                    const SizedBox(height: 6),
                    TagPill(
                      icon: Icons.person_off_outlined,
                      label: s.inactiveLabel,
                      color: AppColors.dark,
                      background: AppColors.neutralSoft,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (isWorker) ...[
          gap,
          _PaceCard(pace: detail.pace, name: person.fullName),
          gap,
          EarningsPanel(
            workerId: person.id,
            belowChart: CollapsibleCard(
              title: s.assignedJobs,
              count: detail.jobs.all.length,
              plain: true,
              expanded: _jobsExpanded,
              onChanged: (v) => _jobsExpanded = v,
              children: [
                if (detail.jobs.all.isEmpty) Text(s.noJobs, style: AppText.small),
                for (final job in detail.jobs.all)
                  JobCard(job: job, onTap: () => context.openJob(job.jobId)),
              ],
            ),
          ),
        ],
        if (!isSelf) ...[
          gap,
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _toggleActive(person),
            icon: Icon(person.active ? Icons.person_off_outlined : Icons.person_outline),
            label: Text(person.active ? s.deactivate : s.activate),
          ),
        ],
      ],
    );
  }
}

/// Pace without a heading: two bars - last 5 working days vs usual - and a
/// one-line verdict (↓ drop in red, or "within the usual range").
class _PaceCard extends StatelessWidget {
  const _PaceCard({required this.pace, required this.name});

  final PaceInfo pace;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final usual = pace.usualCentsPerDay ?? 0.0;
    final maxValue = math.max(pace.recentCentsPerDay, usual);

    Widget bar(String label, double value, Color color) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabelValueRow(
                label: label,
                value: value <= 0 && label == s.paceUsual && !pace.hasHistory ? '–' : s.perWorkingDay(value),
                valueStyle: AppText.body.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Container(
                      height: 12,
                      decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(6)),
                    ),
                    Container(
                      height: 12,
                      width: maxValue <= 0 ? 0 : constraints.maxWidth * (value / maxValue),
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    final (IconData icon, Color color, String verdict) = !pace.hasHistory
        ? (Icons.hourglass_empty, AppColors.muted, s.paceNotEnough)
        : pace.isDrop
            ? (Icons.trending_down, AppColors.danger, s.paceDropAlert(name, pace.dropFraction))
            : (Icons.check_circle_outline, AppColors.success, s.paceOk);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bar(s.paceRecent, pace.recentCentsPerDay, pace.isDrop ? AppColors.dangerMark : AppColors.accent),
          bar(s.paceUsual, usual, AppColors.accentLight),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(verdict, style: AppText.body.copyWith(color: color, fontWeight: FontWeight.w600))),
            ],
          ),
        ],
      ),
    );
  }
}
