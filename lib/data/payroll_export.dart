import 'package:production_tracker/data/engine/calculation_engine.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/payroll.dart';

/// Where the payroll export gets its numbers. Admin only.
///
/// Kept apart from [Repository] on purpose: it is a one-off report, not
/// screen data, and with Supabase it is calculated by the database
/// (payroll_report()), not by the phone's copy of the data.
///
///   SupabasePayrollExport - asks the database (data/supabase/)
///   EnginePayrollExport   - calculates it from the engine's data (demo, tests)
abstract class PayrollExport {
  /// The payroll of the month containing [month]. Only a closed month:
  /// otherwise throws RuleException(payrollMonthNotOver).
  Future<PayrollReport> payrollReport(DateTime month);
}

/// The demo version: the same calculation, in Dart, on the engine's data.
class EnginePayrollExport implements PayrollExport {
  EnginePayrollExport(this._engine);

  final CalculationEngine _engine;

  @override
  Future<PayrollReport> payrollReport(DateTime month) async {
    final data = _engine.data;
    if (!isPayrollMonthClosed(month, data.payrollClosedThrough)) {
      throw const RuleException(RuleViolation.payrollMonthNotOver);
    }
    final people = {for (final p in data.people) p.id: p.fullName};
    final products = {for (final p in data.products) p.id: p.name};
    return buildPayrollReport(
      month: month,
      entries: data.entries,
      workerName: (id) => people[id] ?? id,
      productName: (id) => products[id] ?? id,
    );
  }
}
