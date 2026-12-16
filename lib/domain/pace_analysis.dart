import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/log_entry.dart';

// "Unusual drop in pace" for a worker.
//
// - recent = average output value per WORKED day in the last 5 working days
// - usual  = median output value per WORKED day in the 15 working days before
// - flag when recent < 70% of usual
//
// Only days with logged output count. Workers may log a whole week at once,
// or skip a day and fill it in later, so a day with nothing logged (yet) must
// not look like a slow day. Not logging is a different signal: "last logged"
// on the admin's worker list. If nothing was logged in the recent window at
// all, there is nothing to compare, so nothing is flagged.
//
// The median (the middle value) is used for "usual" because one unusually
// big or small day doesn't move it much. A worker needs at least 5 worked
// days of history before anything is flagged, so new workers aren't flagged.

const recentWindowDays = 5;
const baselineWindowDays = 15;
const minBaselineDays = 5;
const dropThreshold = 0.7;

class PaceInfo {
  const PaceInfo({required this.recentCentsPerDay, required this.usualCentsPerDay});

  final double recentCentsPerDay;

  /// Null when there isn't enough history yet.
  final double? usualCentsPerDay;

  bool get hasHistory => usualCentsPerDay != null && usualCentsPerDay! > 0;

  bool get isDrop => hasHistory && recentCentsPerDay < dropThreshold * usualCentsPerDay!;

  /// How much lower than usual, 0.0 - 1.0 (e.g. 0.55 = 55% lower).
  double get dropFraction => hasHistory ? (1 - recentCentsPerDay / usualCentsPerDay!).clamp(0.0, 1.0) : 0;
}

/// Middle value of a sorted list.
double median(List<int> sorted) {
  if (sorted.isEmpty) return 0;
  final n = sorted.length;
  return n.isOdd ? sorted[n ~/ 2].toDouble() : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
}

PaceInfo analysePace({
  required List<LogEntry> workerEntries,
  required Map<String, int> rateCentsByProduct,
  required DateTime now,
}) {
  final valueByDay = <DateTime, int>{};
  for (final e in workerEntries) {
    final day = e.workDate;
    valueByDay[day] = (valueByDay[day] ?? 0) + e.quantity * (rateCentsByProduct[e.productId] ?? 0);
  }
  final days = workingDaysBefore(now, recentWindowDays + baselineWindowDays);
  // Output of the days actually worked (nothing logged = left out).
  List<int> worked(Iterable<DateTime> window) =>
      window.map((d) => valueByDay[d] ?? 0).where((v) => v > 0).toList()..sort();

  final recent = worked(days.take(recentWindowDays));
  final recentAverage = recent.isEmpty ? 0.0 : recent.fold<int>(0, (sum, v) => sum + v) / recent.length;
  final baseline = worked(days.skip(recentWindowDays));

  if (recent.isEmpty || baseline.length < minBaselineDays) {
    return PaceInfo(recentCentsPerDay: recentAverage, usualCentsPerDay: null);
  }
  return PaceInfo(recentCentsPerDay: recentAverage, usualCentsPerDay: median(baseline));
}
