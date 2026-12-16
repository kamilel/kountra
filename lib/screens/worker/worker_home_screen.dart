import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/job_card.dart';
import 'package:production_tracker/widgets/mini_bars.dart';
import 'package:production_tracker/widgets/next_deadline.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/week_strip.dart';

/// Worker Home: greeting and date, this week's days (Monday to today can be
/// tapped), that day's earnings next to a mini bar chart of the week, this
/// month and the next deadline, and recent jobs as a sideways-scrolling row.
class WorkerHomeScreen extends StatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  State<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends State<WorkerHomeScreen> {
  late final AsyncController<WorkerHomeData> _controller;
  late final String _firstName;

  /// The day shown in the earnings card (tapped in the week strip); null = today.
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    final services = AppScope.of(context);
    final user = services.session.currentUser!;
    _firstName = user.firstName;
    _controller = AsyncController(
      fetch: () => services.repository.workerHome(user.id),
      refreshOn: services.repository, // reload only when data actually changes
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
        AsyncView<WorkerHomeData>(
          controller: _controller,
          builder: (context, data) => _content(context, data, s),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, WorkerHomeData data, AppStrings s) {
    final today = dateOnly(DateTime.now());
    // The chosen day, if it is still in this week (a new week starts on today).
    final chosenIndex = _day == null ? -1 : data.week.indexWhere((d) => isSameDay(d.date, _day!));
    final index = chosenIndex >= 0 ? chosenIndex : data.week.indexWhere((d) => isSameDay(d.date, today));
    final chosen = index < 0 ? null : data.week[index];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeekStrip(
          days: data.week,
          selected: chosen?.date,
          onSelect: (day) => setState(() => _day = day),
        ),
        gap,
        // ---- the chosen day (today by default): big number + this week's
        // bars (gradient hero). Tapping a day above switches it. ----
        AppCard(
          gradient: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final number = LabelledNumber(
                label: s.earnedOn(chosen?.date ?? today),
                value: s.money(chosen?.amountCents ?? data.earnedTodayCents),
                note: s.units(chosen?.units ?? data.unitsToday),
                big: true,
              );
              final bars = MiniBars(
                values: [for (final d in data.week) d.amountCents],
                labels: [for (final d in data.week) s.weekdayInitial(d.date)],
                tooltips: [for (final d in data.week) '${s.date(d.date)}: ${s.money(d.amountCents)}'],
                highlight: index < 0 ? null : index,
              );
              // Side by side on normal phones; stacked when very narrow / large text.
              return constraints.maxWidth >= 300
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [Expanded(child: number), const SizedBox(width: 12), Expanded(child: bars)],
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [number, gap, bars]);
            },
          ),
        ),
        gap,
        // ---- this month + next deadline ----
        AppCard(
          child: SplitNumbers(
            left: LabelledNumber(
              label: s.earnedThisMonth,
              value: s.money(data.earnedMonthCents),
              note: s.units(data.unitsThisMonth),
            ),
            right: NextDeadline(deadline: data.nearestDeadline, note: s.openJobCount(data.openJobCount)),
          ),
        ),
        gap,
        Caption(s.recentJobs),
        gapSmall,
        JobCarousel(
          jobs: data.recentJobs,
          emptyText: s.noRecentJobs,
          // Opens the job inside the Jobs tab, so it always lives in one place.
          onOpen: (job) => context.openJob(job.jobId),
        ),
      ],
    );
  }
}
