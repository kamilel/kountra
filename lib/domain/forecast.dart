import 'dart:math' as math;

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';

// The job forecast: "at the current pace, when will this job be finished,
// and will that be before the deadline?"
//
// 1. Work is measured in VALUE (units x pay rate), so a napkin and a
//    tablecloth count according to their effort, like the progress bar.
// 2. Pace = average value per working day over the last 10 working days
//    (since the job started). Today is left out because it is still in progress.
// 3. Remaining value / pace = working days still needed.
// 4. Counting that many working days from today (skipping weekends and
//    Lithuanian holidays) gives the expected finish date.
// 5. Expected finish <= deadline -> on track, otherwise at risk.
//
// The same steps will become a SQL function in Supabase later.

enum ForecastStatus { done, onTrack, atRisk, noData }

class Forecast {
  const Forecast({
    required this.status,
    required this.progress,
    required this.paceCentsPerDay,
    required this.remainingCents,
    required this.workingDaysLeft,
    this.requiredCentsPerDay,
    this.expectedFinish,
  });

  final ForecastStatus status;
  final double progress;

  /// Current pace: value produced per working day (in cents).
  final double paceCentsPerDay;

  /// Value still to produce (in cents).
  final int remainingCents;

  /// Working days from today until the deadline (both included); 0 if passed.
  final int workingDaysLeft;

  /// Pace needed to finish exactly on the deadline; null if the deadline has passed.
  final int? requiredCentsPerDay;

  /// Null when done or when there is no data to estimate from yet.
  final DateTime? expectedFinish;
}

/// Job progress on one day (for the progress-to-deadline chart).
class ProgressPoint {
  const ProgressPoint(this.date, this.progress);

  final DateTime date;
  final double progress;
}

/// Number of past working days the pace is averaged over.
const paceWindowDays = 10;

int _value(LogEntry e, Map<String, int> rates) => e.quantity * (rates[e.productId] ?? 0);

Forecast forecastJob({
  required List<JobItem> items,
  required Map<String, int> rateCentsByProduct,
  required List<LogEntry> entries,
  required DateTime startDate,
  required DateTime deadline,
  required DateTime now,
}) {
  final today = dateOnly(now);
  final produced = unitsByProduct(entries);
  final progress = jobProgress(items: items, rateCentsByProduct: rateCentsByProduct, producedByProduct: produced);

  var targetValue = 0;
  var producedValue = 0;
  for (final item in items) {
    final rate = rateCentsByProduct[item.productId] ?? 0;
    targetValue += item.target * rate;
    producedValue += math.min(math.max(0, produced[item.productId] ?? 0), item.target) * rate;
  }
  final remaining = math.max(0, targetValue - producedValue);
  final daysLeft = deadline.isBefore(today) ? 0 : countWorkingDays(today, deadline);
  final requiredPace = daysLeft > 0 ? (remaining / daysLeft).ceil() : null;

  if (remaining == 0) {
    return Forecast(
      status: ForecastStatus.done,
      progress: 1,
      paceCentsPerDay: 0,
      remainingCents: 0,
      workingDaysLeft: daysLeft,
    );
  }

  final start = dateOnly(startDate);
  final window = workingDaysBefore(today, paceWindowDays).where((d) => !d.isBefore(start)).toSet();
  final windowValue = entries
      .where((e) => window.contains(e.workDate))
      .fold<int>(0, (sum, e) => sum + _value(e, rateCentsByProduct));
  final pace = window.isEmpty ? 0.0 : windowValue / window.length;

  if (pace <= 0) {
    return Forecast(
      status: ForecastStatus.noData,
      progress: progress,
      paceCentsPerDay: 0,
      remainingCents: remaining,
      workingDaysLeft: daysLeft,
      requiredCentsPerDay: requiredPace,
    );
  }

  final finish = nthWorkingDay(today, (remaining / pace).ceil());
  return Forecast(
    status: finish.isAfter(dateOnly(deadline)) ? ForecastStatus.atRisk : ForecastStatus.onTrack,
    progress: progress,
    paceCentsPerDay: pace,
    remainingCents: remaining,
    workingDaysLeft: daysLeft,
    requiredCentsPerDay: requiredPace,
    expectedFinish: finish,
  );
}

/// Progress at the end of each day, from the job's start until [until].
List<ProgressPoint> progressSeries({
  required List<JobItem> items,
  required Map<String, int> rateCentsByProduct,
  required List<LogEntry> entries,
  required DateTime startDate,
  required DateTime until,
}) {
  final sorted = [...entries]..sort((a, b) => a.workDate.compareTo(b.workDate));
  final produced = <String, int>{};
  final points = <ProgressPoint>[];
  var i = 0;
  for (var d = dateOnly(startDate); !d.isAfter(dateOnly(until)); d = DateTime(d.year, d.month, d.day + 1)) {
    while (i < sorted.length && !sorted[i].workDate.isAfter(d)) {
      final e = sorted[i];
      produced[e.productId] = (produced[e.productId] ?? 0) + e.quantity;
      i++;
    }
    points.add(ProgressPoint(
      d,
      jobProgress(items: items, rateCentsByProduct: rateCentsByProduct, producedByProduct: produced),
    ));
  }
  return points;
}
