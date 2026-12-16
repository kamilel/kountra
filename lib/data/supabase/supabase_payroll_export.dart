import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;

import 'package:production_tracker/data/payroll_export.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/payroll.dart';

/// The real payroll export: the database calculates it (payroll_report() in
/// 06_payroll_and_profile_guard.sql) and also checks that the caller is an
/// admin and that the month is closed. The phone only turns rows into a file.
class SupabasePayrollExport implements PayrollExport {
  SupabasePayrollExport(this._db);

  final SupabaseClient _db;

  @override
  Future<PayrollReport> payrollReport(DateTime month) async {
    final first = monthStart(month);
    final rows = await _rows('${first.year}-${first.month.toString().padLeft(2, '0')}-01');
    return PayrollReport(
      month: first,
      lines: [
        for (final r in rows.cast<Map<String, dynamic>>())
          PayrollLine(
            workerId: r['worker_id'] as String,
            workerName: r['worker_name'] as String,
            productName: r['product_name'] as String,
            rateCents: (r['rate_cents'] as num).toInt(),
            units: (r['units'] as num).toInt(),
            amountCents: (r['amount_cents'] as num).toInt(),
          ),
      ],
    );
  }

  /// Calls the database function; its failures become the app's rule errors.
  Future<List<dynamic>> _rows(String firstDay) async {
    try {
      return await _db.rpc('payroll_report', params: {'p_month': firstDay}) as List<dynamic>;
    } on PostgrestException catch (error) {
      // The database reports broken rules by their RuleViolation name.
      for (final v in RuleViolation.values) {
        if (v.name == error.message) throw RuleException(v);
      }
      debugPrint('payroll_report failed: $error');
      throw const RuleException(RuleViolation.unknown);
    } catch (error) {
      debugPrint('payroll_report failed: $error');
      throw const RuleException(RuleViolation.noConnection);
    }
  }
}
