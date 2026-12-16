import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/data/payroll_export.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/payroll.dart';
import 'package:production_tracker/models/log_entry.dart';

var _n = 0;

LogEntry made(String worker, String product, int qty, int rate, DateTime day, {String? reverses}) => LogEntry(
      id: 'e${_n++}',
      jobId: 'j1',
      productId: product,
      workerId: worker,
      quantity: qty,
      rateCents: rate,
      loggedAt: DateTime.utc(2026, 11, 1, 12),
      workDate: day,
      synced: true,
      reversesId: reverses,
    );

const names = {'w-jonas': 'Jonas', 'w-rasa': 'Rasa; "Kirpėja"', 'p-napkin': 'Napkin', 'p-pillow': 'Pillowcase'};

PayrollReport october(List<LogEntry> entries) => buildPayrollReport(
      month: DateTime(2026, 10, 17), // any day in the month
      entries: entries,
      workerName: (id) => names[id]!,
      productName: (id) => names[id]!,
    );

const enLabels = PayrollCsvLabels(
  worker: 'Worker',
  product: 'Product',
  rate: 'Rate (EUR)',
  units: 'Units',
  amount: 'Amount (EUR)',
  workerTotal: 'Worker total',
  grandTotal: 'Total',
);

void main() {
  group('payroll report', () {
    final undone = made('w-jonas', 'p-napkin', 30, 12, DateTime(2026, 10, 15));
    final entries = [
      made('w-jonas', 'p-napkin', 40, 12, DateTime(2026, 9, 30)), // September: not in it
      made('w-jonas', 'p-napkin', 55, 12, DateTime(2026, 10, 1)), // first day: in
      made('w-jonas', 'p-napkin', 50, 12, DateTime(2026, 10, 31)), // last day: in
      undone,
      made('w-jonas', 'p-napkin', -30, 12, DateTime(2026, 10, 15), reverses: undone.id),
      made('w-rasa', 'p-pillow', 20, 80, DateTime(2026, 10, 5)),
      made('w-rasa', 'p-pillow', 18, 85, DateTime(2026, 10, 20)), // rate changed mid-month
      made('w-jonas', 'p-napkin', 60, 12, DateTime(2026, 11, 2)), // November: not in it
    ];

    test('only that month; reversals cancel; one line per worker, product and rate', () {
      final r = october(entries);
      expect(r.month, DateTime(2026, 10, 1));
      expect(r.lines.map((l) => (l.workerName, l.productName, l.rateCents, l.units, l.amountCents)), [
        ('Jonas', 'Napkin', 12, 105, 1260),
        ('Rasa; "Kirpėja"', 'Pillowcase', 80, 20, 1600),
        ('Rasa; "Kirpėja"', 'Pillowcase', 85, 18, 1530),
      ]);
      expect(r.totalCents, 4390); // the same numbers the SQL check gives
      expect(r.totalUnits, 143);
    });

    test('the total equals plain pay of the month (the same rule as Earnings)', () {
      final inOctober = entries.where((e) => e.workDate.month == 10);
      expect(october(entries).totalCents, sumAmountCents(inOctober));
    });

    test('an entry and its reversal leave no line at all', () {
      final r = october([undone, made('w-jonas', 'p-napkin', -30, 12, DateTime(2026, 10, 15), reverses: undone.id)]);
      expect(r.isEmpty, isTrue);
    });
  });

  group('closed months', () {
    test('newest closed month first; nothing closed = nothing to export', () {
      expect(closedPayrollMonths(null), isEmpty);
      final months = closedPayrollMonths(DateTime(2026, 10, 31), count: 3);
      expect(months, [DateTime(2026, 10, 1), DateTime(2026, 9, 1), DateTime(2026, 8, 1)]);
      expect(closedPayrollMonths(DateTime(2026, 1, 31), count: 2), [DateTime(2026, 1, 1), DateTime(2025, 12, 1)]);
    });

    test('a month counts as closed only when all of it is', () {
      expect(isPayrollMonthClosed(DateTime(2026, 10, 5), DateTime(2026, 10, 31)), isTrue);
      expect(isPayrollMonthClosed(DateTime(2026, 11, 5), DateTime(2026, 10, 31)), isFalse);
      expect(isPayrollMonthClosed(DateTime(2026, 10, 5), null), isFalse);
    });
  });

  group('CSV', () {
    final report = october([
      made('w-jonas', 'p-napkin', 105, 12, DateTime(2026, 10, 1)),
      made('w-rasa', 'p-pillow', 20, 80, DateTime(2026, 10, 5)),
      made('w-rasa', 'p-pillow', 18, 85, DateTime(2026, 10, 20)),
    ]);

    test('English: commas, decimal points, worker subtotals and a grand total', () {
      final rows = payrollCsv(report, labels: enLabels, decimalComma: false).split('\r\n');
      expect(rows, [
        'Worker,Product,Rate (EUR),Units,Amount (EUR)',
        'Jonas,Napkin,0.12,105,12.60',
        'Jonas,Worker total,,105,12.60',
        // A name with quotes is wrapped in quotes, its own quotes doubled.
        '"Rasa; ""Kirpėja""",Pillowcase,0.80,20,16.00',
        '"Rasa; ""Kirpėja""",Pillowcase,0.85,18,15.30',
        '"Rasa; ""Kirpėja""",Worker total,,38,31.30',
        'Total,,,143,43.90',
      ]);
    });

    test('Lithuanian: semicolons and decimal commas (what Excel expects there)', () {
      final rows = payrollCsv(report, labels: enLabels, decimalComma: true).split('\r\n');
      expect(rows[1], 'Jonas;Napkin;0,12;105;12,60');
      // The name contains ";" now, so it is quoted.
      expect(rows[3], '"Rasa; ""Kirpėja""";Pillowcase;0,80;20;16,00');
      expect(rows.last, 'Total;;;143;43,90');
    });

    test('names that look like formulas stay plain text', () {
      final r = buildPayrollReport(
        month: DateTime(2026, 10, 1),
        entries: [made('w-x', 'p-x', 1, 100, DateTime(2026, 10, 2))],
        workerName: (_) => '=HYPERLINK("x")',
        productName: (_) => '+1',
      );
      final row = payrollCsv(r, labels: enLabels, decimalComma: false).split('\r\n')[1];
      expect(row, '"\'=HYPERLINK(""x"")",\'+1,1.00,1,1.00');
    });

    test('file name', () {
      expect(payrollFileName(DateTime(2026, 3, 1)), 'payroll_2026-03.csv');
    });
  });

  group('demo export', () {
    test('the last closed month adds up to the log; an open month is refused', () async {
      final demo = DemoRepository(latency: Duration.zero);
      final export = EnginePayrollExport(demo);
      final closed = (await demo.payrollClosedThrough())!;

      final report = await export.payrollReport(closed);
      expect(report.isEmpty, isFalse);
      final inMonth = demo.data.entries.where((e) => isSameMonth(e.workDate, closed));
      expect(report.totalCents, sumAmountCents(inMonth));
      expect(report.totalUnits, sumUnits(inMonth));

      expect(export.payrollReport(DateTime.now()), throwsA(isA<RuleException>()
          .having((e) => e.violation, 'violation', RuleViolation.payrollMonthNotOver)));
    });
  });
}
