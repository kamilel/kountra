import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:production_tracker/data/payroll_export.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/payroll.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/payroll_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_sheet.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/job_picker_sheet.dart' show SheetOption;

/// Admin, Profile > Payroll: "Export payroll".
/// 1. pick a closed month in a sheet;
/// 2. the totals come from [payroll] (with Supabase: calculated by the database);
/// 3. they are turned into a CSV file and handed to the phone's share sheet
///    (Mail, Files, AirDrop, Excel...).
class PayrollExportButton extends StatefulWidget {
  const PayrollExportButton({super.key, required this.payroll, required this.closedThrough});

  final PayrollExport payroll;

  /// Last day of the last closed month (null = nothing closed: disabled).
  final DateTime? closedThrough;

  @override
  State<PayrollExportButton> createState() => _PayrollExportButtonState();
}

class _PayrollExportButtonState extends State<PayrollExportButton> {
  bool _busy = false;

  Future<void> _chooseMonth() async {
    final s = AppStrings.of(context);
    final months = closedPayrollMonths(widget.closedThrough);
    final month = await showAppSheet<DateTime>(
      context,
      builder: (sheetContext) => AppSheetBody(
        title: s.exportPayrollTitle,
        header: Text(s.exportPayrollNote, style: AppText.small),
        children: [
          for (final (index, m) in months.indexed)
            SheetOption(
              title: s.monthYear(m),
              subtitle: index == 0 ? s.latestClosed : null,
              selected: false,
              leading: const Icon(Icons.calendar_month_outlined, color: AppColors.dark),
              onTap: () => Navigator.of(sheetContext).pop(m),
            ),
        ],
      ),
    );
    if (month == null || !mounted) return;
    await _export(month);
  }

  Future<void> _export(DateTime month) async {
    final s = AppStrings.of(context);
    // Where the share popover points from (needed on iPad, harmless on iPhone).
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;

    setState(() => _busy = true);
    String? message;
    try {
      final report = await widget.payroll.payrollReport(month);
      if (report.isEmpty) {
        message = s.payrollNothingLogged;
      } else {
        final csv = payrollCsv(report, labels: s.payrollCsvLabels, decimalComma: s.isLithuanian);
        final name = payrollFileName(report.month);
        // The invisible "BOM" mark first tells Excel the file is UTF-8, so
        // Lithuanian letters (š, ė, ū) show correctly.
        await SharePlus.instance.share(ShareParams(
          files: [XFile.fromData(utf8.encode('﻿$csv'), mimeType: 'text/csv', name: name)],
          fileNameOverrides: [name],
          subject: s.payrollSubject(report.month),
          sharePositionOrigin: origin,
        ));
      }
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) showToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final anyClosed = closedPayrollMonths(widget.closedThrough, count: 1).isNotEmpty;
    return OutlinedButton.icon(
      onPressed: _busy || !anyClosed ? null : _chooseMonth,
      icon: _busy
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.ios_share),
      label: Text(s.exportPayroll),
    );
  }
}
