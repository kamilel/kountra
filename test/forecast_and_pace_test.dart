import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/pace_analysis.dart';
import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';

LogEntry made(DateTime day, int qty, {String product = 'napkin', String worker = 'w1'}) => LogEntry(
      id: 'e-${day.toIso8601String()}-$product-$worker',
      jobId: 'j1',
      productId: product,
      workerId: worker,
      quantity: qty,
      rateCents: 10,
      loggedAt: DateTime(day.year, day.month, day.day, 12).toUtc(),
      synced: true,
    );

void main() {
  group('working days (Lithuania)', () {
    test('Easter and fixed public holidays', () {
      expect(easterSunday(2026), DateTime(2026, 4, 5));
      expect(easterSunday(2027), DateTime(2027, 3, 28));
      expect(isLithuanianHoliday(DateTime(2026, 4, 6)), isTrue); // Easter Monday
      expect(isLithuanianHoliday(DateTime(2026, 4, 7)), isFalse);
      expect(isLithuanianHoliday(DateTime(2026, 2, 16)), isTrue);
      expect(isLithuanianHoliday(DateTime(2026, 12, 24)), isTrue);
      expect(isWorkingDay(DateTime(2026, 10, 17)), isFalse); // Saturday
      expect(isWorkingDay(DateTime(2026, 10, 16)), isTrue); // Friday
    });

    test('counting working days skips weekends and holidays', () {
      // 21-31 Dec 2026: Mon-Wed work, 24-25 holidays, weekend, then Mon-Thu work.
      expect(countWorkingDays(DateTime(2026, 12, 21), DateTime(2026, 12, 31)), 7);
      expect(countWorkingDays(DateTime(2026, 10, 15), DateTime(2026, 10, 14)), 0);
    });

    test('nth working day and the days before', () {
      expect(nthWorkingDay(DateTime(2026, 10, 16), 1), DateTime(2026, 10, 16)); // Friday counts
      expect(nthWorkingDay(DateTime(2026, 10, 16), 2), DateTime(2026, 10, 19)); // then Monday
      expect(workingDaysBefore(DateTime(2026, 10, 19), 3), [
        DateTime(2026, 10, 16),
        DateTime(2026, 10, 15),
        DateTime(2026, 10, 14),
      ]);
    });
  });

  group('forecast', () {
    // Job: 100 napkins (value 1000 cents). Started Monday 5 Oct.
    // 10 napkins on each of the 7 working days 5-13 Oct -> 70 made, pace 100 cents/day.
    const items = [JobItem(productId: 'napkin', target: 100)];
    const rates = {'napkin': 10};
    final start = DateTime(2026, 10, 5);
    final now = DateTime(2026, 10, 14, 12); // Wednesday
    final entries = [
      for (final d in [5, 6, 7, 8, 9, 12, 13]) made(DateTime(2026, 10, d), 10),
    ];

    Forecast forecast(DateTime deadline, List<LogEntry> list) => forecastJob(
          items: items,
          rateCentsByProduct: rates,
          entries: list,
          startDate: start,
          deadline: deadline,
          now: now,
        );

    test('on track: 3 more working days needed, finishes Friday, deadline later', () {
      final f = forecast(DateTime(2026, 10, 20), entries);
      expect(f.paceCentsPerDay, 100);
      expect(f.remainingCents, 300);
      expect(f.expectedFinish, DateTime(2026, 10, 16));
      expect(f.status, ForecastStatus.onTrack);
      expect(f.workingDaysLeft, 5); // Wed, Thu, Fri, Mon, Tue
      expect(f.requiredCentsPerDay, 60);
    });

    test('at risk: the deadline is before the expected finish', () {
      expect(forecast(DateTime(2026, 10, 15), entries).status, ForecastStatus.atRisk);
    });

    test('done when everything is produced', () {
      final all = [...entries, made(DateTime(2026, 10, 14), 30)];
      expect(forecast(DateTime(2026, 10, 20), all).status, ForecastStatus.done);
    });

    test('no data before anything is produced', () {
      final f = forecast(DateTime(2026, 10, 20), const []);
      expect(f.status, ForecastStatus.noData);
      expect(f.expectedFinish, isNull);
    });

    test('progress series climbs day by day', () {
      final series = progressSeries(
        items: items,
        rateCentsByProduct: rates,
        entries: entries,
        startDate: start,
        until: DateTime(2026, 10, 13),
      );
      expect(series.length, 9); // 5..13 Oct, weekends included
      expect(series.first.progress, closeTo(0.1, 1e-9));
      expect(series.last.progress, closeTo(0.7, 1e-9));
    });
  });

  group('pace drop', () {
    final now = DateTime(2026, 10, 14, 12);
    final days = workingDaysBefore(now, recentWindowDays + baselineWindowDays);
    final recent = days.take(recentWindowDays);
    final baseline = days.skip(recentWindowDays);

    PaceInfo pace(int recentQty, int baselineQty, {int baselineDays = baselineWindowDays}) => analysePace(
          workerEntries: [
            for (final d in recent) made(d, recentQty),
            for (final d in baseline.take(baselineDays)) made(d, baselineQty),
          ],
          rateCentsByProduct: const {'napkin': 10},
          now: now,
        );

    test('a big drop is flagged', () {
      final p = pace(40, 100);
      expect(p.isDrop, isTrue);
      expect(p.dropFraction, closeTo(0.6, 1e-9));
    });

    test('a small dip is not flagged', () {
      expect(pace(90, 100).isDrop, isFalse);
    });

    test('new workers without enough history are never flagged', () {
      final p = pace(10, 100, baselineDays: minBaselineDays - 1);
      expect(p.hasHistory, isFalse);
      expect(p.isDrop, isFalse);
    });

    test('median: odd and even counts', () {
      expect(median([1, 5, 9]), 5);
      expect(median([1, 3, 5, 100]), 4);
    });
  });
}
