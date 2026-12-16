import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/job_list_sections.dart';
import 'package:production_tracker/widgets/label_value_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/search_field.dart';
import 'package:production_tracker/widgets/status_pill.dart';

/// Admin Workers tab: search with a blue "+" button, Active and Inactive
/// sections. A ↓ tag marks workers whose pace dropped unusually.
class AdminWorkersScreen extends StatefulWidget {
  const AdminWorkersScreen({super.key});

  @override
  State<AdminWorkersScreen> createState() => _AdminWorkersScreenState();
}

class _AdminWorkersScreenState extends State<AdminWorkersScreen> {
  late final AsyncController<List<WorkerRow>> _controller;
  final _search = TextEditingController();
  final _sections = SectionState();

  @override
  void initState() {
    super.initState();
    final repository = AppScope.of(context).repository;
    _controller = AsyncController(fetch: repository.adminWorkers, refreshOn: repository);
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return TabPage(
      // Pull-to-refresh downloads the latest data; this screen then redraws by itself.
      onRefresh: AppScope.of(context).repository.refresh,
      children: [
        Row(
          children: [
            Expanded(child: SearchField(controller: _search, hint: s.searchWorkers)),
            const SizedBox(width: 8),
            RoundIconButton(
              icon: Icons.person_add_alt_1_outlined,
              filled: true,
              tooltip: s.newWorker,
              onPressed: () => context.push(Routes.newWorker),
            ),
          ],
        ),
        gap,
        AsyncView<List<WorkerRow>>(
          controller: _controller,
          builder: (context, rows) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _sectionsFor(rows, s),
          ),
        ),
      ],
    );
  }

  List<Widget> _sectionsFor(List<WorkerRow> rows, AppStrings s) {
    List<Widget> cards(List<WorkerRow> list) => list.isEmpty
        ? [Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.noMatches, style: AppText.small))]
        : [for (final row in list) _WorkerCard(row: row)];

    if (_search.text.trim().isNotEmpty) {
      return cards(
        rows
            .where((r) => matchesQuery(r.person.fullName, _search.text) || matchesQuery(r.person.username, _search.text))
            .toList(),
      );
    }
    final active = rows.where((r) => r.person.active).toList();
    final inactive = rows.where((r) => !r.person.active).toList();
    return [
      CollapsibleCard(
        key: const ValueKey('active'),
        plain: true,
        title: s.activeSection,
        count: active.length,
        expanded: _sections.isExpanded('active', byDefault: true),
        onChanged: (v) => _sections.set('active', v),
        children: cards(active),
      ),
      CollapsibleCard(
        key: const ValueKey('inactive'),
        plain: true,
        title: s.inactiveSection,
        count: inactive.length,
        expanded: _sections.isExpanded('inactive', byDefault: false),
        onChanged: (v) => _sections.set('inactive', v),
        children: cards(inactive),
      ),
    ];
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({required this.row});

  final WorkerRow row;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final person = row.person;
    final isAdmin = person.role == Role.admin;

    return Padding(
      padding: const EdgeInsets.only(bottom: kGap),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        onTap: () => context.openWorker(person.id),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: person.active ? AppColors.accentSoft : AppColors.neutralSoft,
                shape: BoxShape.circle,
              ),
              child: Text(person.initials, style: AppText.title.copyWith(color: AppColors.accent)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: EdgeRow(
                baseline: false,
                spacing: 8,
                leading: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.fullName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title),
                    Text(isAdmin ? s.roleAdmin : s.openJobCount(row.openJobCount), style: AppText.small),
                    if (!isAdmin && person.active)
                      Text(
                        s.lastLogged(row.lastWorkDate),
                        // Red when it's been a while: a reminder to check in with them.
                        style: AppText.small.copyWith(color: _overdue(row.lastWorkDate) ? AppColors.danger : AppColors.muted),
                      ),
                    if (row.pace.isDrop) ...[
                      const SizedBox(height: 6),
                      TagPill(
                        icon: Icons.trending_down,
                        label: '${s.pace}: -${s.percent(row.pace.dropFraction)}',
                        color: AppColors.danger,
                        background: AppColors.dangerSoft,
                      ),
                    ],
                  ],
                ),
                trailing: isAdmin
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(s.money(row.earnedThisMonthCents), textAlign: TextAlign.end, style: AppText.title),
                          Text(s.thisMonth, textAlign: TextAlign.end, style: AppText.small),
                        ],
                      ),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// True when the person hasn't logged work for [loggingOverdueDays] or more.
bool _overdue(DateTime? lastWorkDate) =>
    lastWorkDate == null || daysBetween(lastWorkDate, DateTime.now()) >= loggingOverdueDays;
