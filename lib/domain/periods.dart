import 'package:production_tracker/domain/calculations.dart';

enum PeriodPreset { today, thisWeek, thisMonth, lastMonth, custom }

/// A range of whole days: from [start] (inclusive) to [endExclusive].
/// Local dates, built from year/month/day so daylight saving can't shift them.
class DateRange {
  const DateRange(this.start, this.endExclusive);

  final DateTime start;
  final DateTime endExclusive;

  /// The last day in the range.
  DateTime get lastDay => DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);

  bool contains(DateTime localTime) => !localTime.isBefore(start) && localTime.isBefore(endExclusive);

  /// Every day in the range, in order.
  List<DateTime> get days {
    final result = <DateTime>[];
    for (var d = start; d.isBefore(endExclusive); d = DateTime(d.year, d.month, d.day + 1)) {
      result.add(d);
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.endExclusive == endExclusive;

  @override
  int get hashCode => Object.hash(start, endExclusive);
}

/// The date range for a preset. Weeks start on Monday (as in Lithuania).
DateRange rangeForPreset(PeriodPreset preset, DateTime now, {DateRange? custom}) {
  final today = dateOnly(now);
  final y = today.year;
  final m = today.month;
  final d = today.day;
  final monday = DateTime(y, m, d - (today.weekday - DateTime.monday));
  return switch (preset) {
    PeriodPreset.today => DateRange(today, DateTime(y, m, d + 1)),
    PeriodPreset.thisWeek => DateRange(monday, DateTime(monday.year, monday.month, monday.day + 7)),
    PeriodPreset.thisMonth => DateRange(DateTime(y, m, 1), DateTime(y, m + 1, 1)),
    PeriodPreset.lastMonth => DateRange(DateTime(y, m - 1, 1), DateTime(y, m, 1)),
    PeriodPreset.custom => custom ?? DateRange(today, DateTime(y, m, d + 1)),
  };
}
