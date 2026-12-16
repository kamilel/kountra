import 'dart:math' as math;

import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/product.dart';

// Pure calculation functions: data in, numbers out.
// No Flutter, no database - which makes them easy to unit test
// (see test/calculations_test.dart) and easy to mirror in SQL later.

/// Total pay for a set of entries, in cents.
int sumAmountCents(Iterable<LogEntry> entries) =>
    entries.fold<int>(0, (sum, e) => sum + e.amountCents);

/// Total units for a set of entries.
int sumUnits(Iterable<LogEntry> entries) => entries.fold<int>(0, (sum, e) => sum + e.quantity);

/// Units per product id.
Map<String, int> unitsByProduct(Iterable<LogEntry> entries) {
  final result = <String, int>{};
  for (final e in entries) {
    result[e.productId] = (result[e.productId] ?? 0) + e.quantity;
  }
  return result;
}

/// Job progress from 0.0 to 1.0, weighted by value.
///
/// Units of different products can't simply be added: a napkin takes minutes,
/// a tablecloth much longer. The pay rate reflects the effort, so each product
/// counts by (units x rate). Overproduction of one product is capped at its
/// target, so it can't hide that another product is behind.
double jobProgress({
  required List<JobItem> items,
  required Map<String, int> rateCentsByProduct,
  required Map<String, int> producedByProduct,
}) {
  var targetValue = 0;
  var producedValue = 0;
  for (final item in items) {
    final rate = rateCentsByProduct[item.productId] ?? 0;
    final produced = math.max(0, producedByProduct[item.productId] ?? 0);
    targetValue += item.target * rate;
    producedValue += math.min(produced, item.target) * rate;
  }
  if (targetValue <= 0) return 0;
  return producedValue / targetValue;
}

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

bool isSameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

/// Whole calendar days from [from] to [to] (negative if [to] is earlier).
/// Uses UTC dates, so daylight-saving changes can't make it off by one.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

/// The pay rate that applied on [day], from a product's rate history
/// (oldest first). Used when work is logged for an earlier day: that work
/// is paid at the rate of the day it was done, not today's.
int rateOn(DateTime day, {required List<RateChange> history, required int currentRateCents}) {
  var rate = history.isEmpty ? currentRateCents : history.first.rateCents;
  for (final change in history) {
    if (!dateOnly(change.from).isAfter(dateOnly(day))) rate = change.rateCents;
  }
  return rate;
}
