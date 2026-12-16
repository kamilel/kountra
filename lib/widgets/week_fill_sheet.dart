import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/week_fill.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/pill_chips.dart';

/// Opens "Fill from a week" for one worker on one job. Returns the batch ID
/// of what was filled (for Undo) and how many days, or null if closed
/// without filling.
///
/// Layout, top to bottom:
/// - which week to fill: This week / Previous week
/// - which week to copy from: ◀ 9–15 Nov ▶ (always before the filled week)
/// - one row per weekday with a tick box: target day + what will be copied.
///   Days that can't be filled are greyed out with the reason; weekends and
///   holidays are never ticked automatically.
///
/// The phone only sends WHICH days are ticked; the repository recalculates
/// the quantities itself and applies the same rules as logging by hand.
Future<(String, int)?> showWeekFillSheet(
  BuildContext context, {
  required String jobId,
  required String workerId,
  required String actingUserId,
}) {
  return showModalBottomSheet<(String, int)>(
    context: context,
    useRootNavigator: true, // above the floating tab bar
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radius))),
    builder: (context) => _WeekFillSheet(jobId: jobId, workerId: workerId, actingUserId: actingUserId),
  );
}

class _WeekFillSheet extends StatefulWidget {
  const _WeekFillSheet({required this.jobId, required this.workerId, required this.actingUserId});

  final String jobId;
  final String workerId;
  final String actingUserId;

  @override
  State<_WeekFillSheet> createState() => _WeekFillSheetState();
}

class _WeekFillSheetState extends State<_WeekFillSheet> {
  late final AppServices _services;

  /// 0 = this week, 1 = previous week.
  int _weeksBack = 0;
  late DateTime _source;

  WeekFillData? _plan;
  Set<DateTime> _ticked = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  int _request = 0;

  DateTime get _target {
    final thisWeek = weekStart(DateTime.now());
    return DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7 * _weeksBack);
  }

  DateTime _addWeeks(DateTime monday, int weeks) => DateTime(monday.year, monday.month, monday.day + 7 * weeks);

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _source = _addWeeks(_target, -1); // default: the week before the one being filled
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final plan = await _services.repository.weekFillPlan(
        jobId: widget.jobId,
        workerId: widget.workerId,
        actingUserId: widget.actingUserId,
        sourceWeek: _source,
        targetWeek: _target,
      );
      if (!mounted || request != _request) return; // an older answer arriving late
      setState(() {
        _plan = plan;
        _ticked = {for (final d in plan.days) if (d.preTicked) d.targetDate};
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = AppStrings.of(context).violation(RuleViolation.unknown);
      });
    }
  }

  void _setTarget(int weeksBack) {
    _weeksBack = weeksBack;
    _source = _addWeeks(_target, -1);
    _load();
  }

  void _moveSource(int weeks) {
    _source = _addWeeks(_source, weeks);
    _load();
  }

  Future<void> _fill() async {
    final s = AppStrings.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final batchId = await _services.repository.fillFromWeek(
        jobId: widget.jobId,
        workerId: widget.workerId,
        actingUserId: widget.actingUserId,
        sourceWeek: _source,
        targetDays: _ticked.toList(),
      );
      if (mounted) Navigator.of(context).pop((batchId, _ticked.length));
    } on RuleException catch (e) {
      if (mounted) setState(() => _error = s.violation(e.violation));
    } catch (_) {
      if (mounted) setState(() => _error = s.violation(RuleViolation.unknown));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final media = MediaQuery.of(context);
    // The copy-from week must stay before the week being filled.
    final canGoLater = _addWeeks(_source, 1).isBefore(_target);

    return SizedBox(
      height: media.size.height * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(s.fillFromWeek, style: AppText.headline.copyWith(fontSize: 22)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Caption(s.fillInto),
                const SizedBox(height: 8),
                PillChips<int>(
                  options: [(0, s.fillThisWeek), (1, s.fillPreviousWeek)],
                  selected: _weeksBack,
                  onSelected: _setTarget,
                ),
                const SizedBox(height: 16),
                Caption(s.fillFrom),
                const SizedBox(height: 4),
                Row(
                  children: [
                    IconButton(
                      tooltip: MaterialLocalizations.of(context).previousPageTooltip,
                      onPressed: () => _moveSource(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        s.weekRange(_source),
                        textAlign: TextAlign.center,
                        style: AppText.title,
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                      onPressed: canGoLater ? () => _moveSource(1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 24),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final day in _plan?.days ?? const <FillDay>[]) _dayRow(day, s),
                    ],
                  ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + media.padding.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(_error!, style: AppText.small.copyWith(color: AppColors.danger)),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: _saving || _loading || _ticked.isEmpty ? null : _fill,
                  child: Text(s.fillDays(_ticked.length)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayRow(FillDay day, AppStrings s) {
    final names = _plan?.productNames ?? const <String, String>{};
    final copied = [
      for (final q in day.quantities.entries) '${s.number(q.value)} × ${names[q.key] ?? q.key}',
    ].join(' · ');
    // Fillable rows show what will be copied; blocked rows show why not.
    final detail = day.canFill ? copied : s.fillBlock(day.block);
    final ticked = _ticked.contains(day.targetDate);

    return Opacity(
      opacity: day.canFill ? 1 : 0.45, // greyed out when it can't be filled
      child: CheckboxListTile(
        value: day.canFill && ticked,
        onChanged: day.canFill
            ? (v) => setState(() => v == true ? _ticked.add(day.targetDate) : _ticked.remove(day.targetDate))
            : null,
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(s.shortDate(day.targetDate), style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(
          detail,
          style: AppText.small,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        secondary: isSameDay(day.targetDate, DateTime.now())
            ? Text(s.dayToday, style: AppText.small.copyWith(color: AppColors.accent, fontWeight: FontWeight.w700))
            : null,
      ),
    );
  }
}
