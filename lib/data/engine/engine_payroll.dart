part of 'calculation_engine.dart';

/// Payroll months.
mixin _PayrollEngine on _EngineBase {
  // ---------------- payroll ----------------

  @override
  Future<DateTime?> payrollClosedThrough() => _respond(() => _data.payrollClosedThrough);

  @override
  Future<void> closeNextPayrollMonth() => _respond(() {
        final closed = _data.payrollClosedThrough;
        final today = dateOnly(DateTime.now());
        // The month after the last closed one (or last month, if none closed).
        final first = closed == null
            ? DateTime(today.year, today.month - 1, 1)
            : DateTime(closed.year, closed.month, closed.day + 1);
        final last = DateTime(first.year, first.month + 1, 0);
        if (!last.isBefore(today)) throw const RuleException(RuleViolation.payrollMonthNotOver);
        _data.payrollClosedThrough = last;
        notifyListeners();
      });
}
