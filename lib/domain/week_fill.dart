import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/log_entry.dart';

// "Fill from a week": copy what a worker made on each weekday of a SOURCE
// week to the same weekday of a TARGET week (Monday -> Monday ...), on one job.
//
// The result is a plan - one row per weekday - that the screen shows with
// tick boxes. Saving the ticked rows creates ordinary entries (one batch),
// checked by exactly the same rules as logging by hand.

/// Why a day can't be filled (shown greyed out with this reason).
enum FillBlock { none, future, beforeJobStart, payrollClosed, alreadyLogged, nothingToCopy }

class FillDay {
  const FillDay({
    required this.sourceDate,
    required this.targetDate,
    required this.quantities,
    required this.block,
    required this.preTicked,
  });

  final DateTime sourceDate;
  final DateTime targetDate;

  /// productId -> units made on the source day (after undos/corrections).
  final Map<String, int> quantities;

  final FillBlock block;

  /// Ticked when the sheet opens: fillable AND a normal working day
  /// (weekends and holidays are allowed but never ticked automatically).
  final bool preTicked;

  bool get canFill => block == FillBlock.none;
}

/// Monday of the week [day] is in (weeks start on Monday in Lithuania).
DateTime weekStart(DateTime day) {
  final d = dateOnly(day);
  return DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));
}

/// Net units per product on [day] (entries + reversals), positive only.
Map<String, int> _madeOn(Iterable<LogEntry> entries, DateTime day) {
  final net = <String, int>{};
  for (final e in entries.where((e) => isSameDay(e.workDate, day))) {
    net[e.productId] = (net[e.productId] ?? 0) + e.quantity;
  }
  net.removeWhere((_, units) => units <= 0);
  return net;
}

/// The plan for copying [sourceWeek] into [targetWeek].
/// [entries] = this worker's entries on this job.
List<FillDay> planWeekFill({
  required DateTime sourceWeek,
  required DateTime targetWeek,
  required List<LogEntry> entries,
  required DateTime today,
  required DateTime jobStart,
  required DateTime? payrollClosedThrough,
  required bool byAdmin,
}) {
  final source = weekStart(sourceWeek);
  final target = weekStart(targetWeek);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final sourceDate = DateTime(source.year, source.month, source.day + i);
        final targetDate = DateTime(target.year, target.month, target.day + i);
        final quantities = _madeOn(entries, sourceDate);
        final rule = checkWorkDate(
          workDate: targetDate,
          today: today,
          jobStart: jobStart,
          payrollClosedThrough: payrollClosedThrough,
          byAdmin: byAdmin,
        );
        final block = switch (rule) {
          RuleViolation.workDateInFuture => FillBlock.future,
          RuleViolation.workDateBeforeJobStart => FillBlock.beforeJobStart,
          RuleViolation.payrollClosed => FillBlock.payrollClosed,
          _ when _madeOn(entries, targetDate).isNotEmpty => FillBlock.alreadyLogged,
          _ when quantities.isEmpty => FillBlock.nothingToCopy,
          _ => FillBlock.none,
        };
        return FillDay(
          sourceDate: sourceDate,
          targetDate: targetDate,
          quantities: quantities,
          block: block,
          preTicked: block == FillBlock.none && isWorkingDay(targetDate),
        );
      }(),
  ];
}
