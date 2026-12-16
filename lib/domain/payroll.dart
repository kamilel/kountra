import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/models/log_entry.dart';

// Payroll export: the pay of one closed month, and the CSV file made from it.
// Pure functions, no Flutter and no database (see test/payroll_test.dart).
//
// With Supabase, the lines come from the database function payroll_report()
// (06_payroll_and_profile_guard.sql), so the official number is calculated
// on the server. [buildPayrollReport] is the same calculation in Dart, for
// the demo version and the tests.

/// One row of the payroll: a worker's units of one product at one rate.
/// (A product appears twice for a worker if its rate changed mid-month.)
class PayrollLine {
  const PayrollLine({
    required this.workerId,
    required this.workerName,
    required this.productName,
    required this.rateCents,
    required this.units,
    required this.amountCents,
  });

  final String workerId;
  final String workerName;
  final String productName;
  final int rateCents;
  final int units;
  final int amountCents;
}

/// The payroll of one month. [month] = the first day of the month.
/// [lines] are sorted by worker, then product, then rate.
class PayrollReport {
  const PayrollReport({required this.month, required this.lines});

  final DateTime month;
  final List<PayrollLine> lines;

  int get totalCents => lines.fold<int>(0, (sum, l) => sum + l.amountCents);

  int get totalUnits => lines.fold<int>(0, (sum, l) => sum + l.units);

  bool get isEmpty => lines.isEmpty;
}

DateTime monthStart(DateTime day) => DateTime(day.year, day.month, 1);

DateTime monthEnd(DateTime day) => DateTime(day.year, day.month + 1, 0);

/// Is the whole of [month] (any day in it) inside the closed payroll period?
bool isPayrollMonthClosed(DateTime month, DateTime? closedThrough) =>
    closedThrough != null && !monthEnd(month).isAfter(dateOnly(closedThrough));

/// The months that can be exported, newest first: the last closed month and
/// the [count] - 1 months before it. Empty if no month is closed yet.
List<DateTime> closedPayrollMonths(DateTime? closedThrough, {int count = 12}) {
  if (closedThrough == null) return const [];
  final newest = isPayrollMonthClosed(closedThrough, closedThrough)
      ? monthStart(closedThrough)
      : DateTime(closedThrough.year, closedThrough.month - 1, 1); // only part of that month is closed
  return [for (var i = 0; i < count; i++) DateTime(newest.year, newest.month - i, 1)];
}

/// The payroll of [month] from log entries - the same rule as the SQL
/// function payroll_report(): group by worker, product and the rate stored
/// on each entry; reversals cancel their originals; groups that net to zero
/// are left out.
PayrollReport buildPayrollReport({
  required DateTime month,
  required Iterable<LogEntry> entries,
  required String Function(String workerId) workerName,
  required String Function(String productId) productName,
}) {
  final first = monthStart(month);
  final last = monthEnd(month);
  final groups = <(String, String, int), List<LogEntry>>{};
  for (final e in entries) {
    if (e.workDate.isBefore(first) || e.workDate.isAfter(last)) continue;
    groups.putIfAbsent((e.workerId, e.productId, e.rateCents), () => []).add(e);
  }

  final lines = [
    for (final group in groups.entries)
      if (sumUnits(group.value) != 0)
        PayrollLine(
          workerId: group.key.$1,
          workerName: workerName(group.key.$1),
          productName: productName(group.key.$2),
          rateCents: group.key.$3,
          units: sumUnits(group.value),
          amountCents: sumAmountCents(group.value),
        ),
  ]..sort((a, b) {
      for (final byField in [
        a.workerName.compareTo(b.workerName),
        a.workerId.compareTo(b.workerId), // two people with the same name stay apart
        a.productName.compareTo(b.productName),
        a.rateCents.compareTo(b.rateCents),
      ]) {
        if (byField != 0) return byField;
      }
      return 0;
    });
  return PayrollReport(month: first, lines: lines);
}

/// Column titles and total labels for the CSV, in the app's language.
class PayrollCsvLabels {
  const PayrollCsvLabels({
    required this.worker,
    required this.product,
    required this.rate,
    required this.units,
    required this.amount,
    required this.workerTotal,
    required this.grandTotal,
  });

  final String worker;
  final String product;
  final String rate;
  final String units;
  final String amount;
  final String workerTotal;
  final String grandTotal;
}

/// The payroll as a CSV file (text), ready to open in Excel or Numbers:
/// one row per line, a subtotal after each worker, a grand total at the end.
///
/// [decimalComma] = Lithuanian format: `;` between columns and `12,50` for
/// money (what Excel expects with Lithuanian settings). Otherwise `,` and `12.50`.
/// Money is a plain number in euros (no € sign), so spreadsheets can add it up.
String payrollCsv(PayrollReport report, {required PayrollCsvLabels labels, required bool decimalComma}) {
  final separator = decimalComma ? ';' : ',';

  String euros(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    final text = '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
    return decimalComma ? text.replaceFirst('.', ',') : text;
  }

  String text(String value) {
    // Spreadsheets run cells starting with = + - @ as formulas: a name
    // typed by an admin must stay plain text.
    var safe = value;
    if (safe.isNotEmpty && '=+-@'.contains(safe[0])) safe = "'$safe";
    final needsQuotes = safe.contains(separator) || safe.contains('"') || safe.contains('\n') || safe.contains('\r');
    return needsQuotes ? '"${safe.replaceAll('"', '""')}"' : safe;
  }

  final rows = <List<String>>[
    [labels.worker, labels.product, labels.rate, labels.units, labels.amount].map(text).toList(),
  ];
  for (var i = 0; i < report.lines.length; i++) {
    final line = report.lines[i];
    rows.add([text(line.workerName), text(line.productName), euros(line.rateCents), '${line.units}', euros(line.amountCents)]);

    final lastOfWorker = i == report.lines.length - 1 || report.lines[i + 1].workerId != line.workerId;
    if (lastOfWorker) {
      final mine = report.lines.where((l) => l.workerId == line.workerId);
      rows.add([
        text(line.workerName),
        text(labels.workerTotal),
        '',
        '${mine.fold<int>(0, (sum, l) => sum + l.units)}',
        euros(mine.fold<int>(0, (sum, l) => sum + l.amountCents)),
      ]);
    }
  }
  rows.add([text(labels.grandTotal), '', '', '${report.totalUnits}', euros(report.totalCents)]);

  return rows.map((row) => row.join(separator)).join('\r\n');
}

/// "payroll_2026-10.csv"
String payrollFileName(DateTime month) => 'payroll_${month.year}-${month.month.toString().padLeft(2, '0')}.csv';
