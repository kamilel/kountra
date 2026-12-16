import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';

LogEntry entry(String productId, int quantity, int rateCents) => LogEntry(
      id: 'e-$productId-$quantity',
      jobId: 'j1',
      productId: productId,
      workerId: 'w1',
      quantity: quantity,
      rateCents: rateCents,
      loggedAt: DateTime.utc(2026, 10, 1, 12),
      synced: true,
    );

void main() {
  group('earnings', () {
    test('pay is units x the rate stored on each entry', () {
      final entries = [entry('napkin', 50, 12), entry('pillowcase', 10, 85)];
      expect(sumAmountCents(entries), 50 * 12 + 10 * 85); // 1450 cents = 14.50 EUR
      expect(sumUnits(entries), 60);
    });

    test('a correction (negative entry) reduces pay', () {
      final entries = [entry('napkin', 50, 12), entry('napkin', -50, 12)];
      expect(sumAmountCents(entries), 0);
    });

    test('no entries means zero', () {
      expect(sumAmountCents(const []), 0);
      expect(sumUnits(const []), 0);
    });
  });

  group('job progress (value-weighted)', () {
    const items = [
      JobItem(productId: 'napkin', target: 2000),
      JobItem(productId: 'pillowcase', target: 500),
    ];
    const rates = {'napkin': 12, 'pillowcase': 85};

    test('all napkins done is far from 80%, because napkins are cheap work', () {
      final p = jobProgress(
        items: items,
        rateCentsByProduct: rates,
        producedByProduct: {'napkin': 2000},
      );
      // 2000*12 / (2000*12 + 500*85) = 24000 / 66500
      expect(p, closeTo(0.361, 0.001));
    });

    test('everything done is 100%', () {
      final p = jobProgress(
        items: items,
        rateCentsByProduct: rates,
        producedByProduct: {'napkin': 2000, 'pillowcase': 500},
      );
      expect(p, 1.0);
    });

    test('overproduction of one product does not count past its target', () {
      final p = jobProgress(
        items: items,
        rateCentsByProduct: rates,
        producedByProduct: {'napkin': 5000},
      );
      expect(p, closeTo(0.361, 0.001));
    });

    test('a job with no items is 0%, not a crash', () {
      expect(
        jobProgress(items: const [], rateCentsByProduct: rates, producedByProduct: const {}),
        0,
      );
    });
  });

  group('dates', () {
    test('days between dates ignores the time of day', () {
      expect(daysBetween(DateTime(2026, 10, 10, 23, 59), DateTime(2026, 10, 11, 0, 1)), 1);
      expect(daysBetween(DateTime(2026, 10, 11), DateTime(2026, 10, 11)), 0);
      expect(daysBetween(DateTime(2026, 10, 15), DateTime(2026, 10, 11)), -4);
    });

    test('days between dates is correct across a daylight-saving change', () {
      // In Lithuania the clocks change on the last Sunday of March and October.
      expect(daysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 30)), 2);
      expect(daysBetween(DateTime(2026, 10, 24), DateTime(2026, 10, 26)), 2);
    });
  });
}
