import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/models/log_entry.dart';

/// Largest quantity in one entry - catches typos like 10000 instead of 100.
const maxUnitsPerEntry = 5000;

/// After this many days without logging, the admin's worker list shows
/// "Last logged" in red. (Workers may log weekly, so less is normal.)
const loggingOverdueDays = 7;

/// How long the Undo button is shown after logging.
const undoVisibleFor = Duration(seconds: 5);

/// How long the server still accepts an undo. A little longer than the button
/// is visible, so a slow connection doesn't make a valid undo fail.
const undoAcceptedFor = Duration(minutes: 2);

/// Null if the quantity is fine, otherwise the broken rule.
RuleViolation? validateQuantity(int? quantity) {
  if (quantity == null || quantity <= 0) return RuleViolation.invalidQuantity;
  if (quantity > maxUnitsPerEntry) return RuleViolation.quantityTooLarge;
  return null;
}

/// IDs of entries that were cancelled by a reversal (undone, deleted or corrected).
Set<String> reversedIds(Iterable<LogEntry> entries) => {
      for (final e in entries)
        if (e.reversesId != null) e.reversesId!,
    };

/// The entries shown in lists: reversals are hidden, and so are the entries
/// they cancelled. Totals still use ALL entries, so the numbers always add up.
List<LogEntry> visibleEntries(Iterable<LogEntry> entries) {
  final reversed = reversedIds(entries);
  return entries.where((e) => e.reversesId == null && !reversed.contains(e.id)).toList();
}

/// Workers can only Undo their own entry, right after logging it, once.
/// Every other correction is done by an admin.
RuleViolation? checkCanUndo({
  required LogEntry entry,
  required String workerId,
  required Set<String> reversed,
  required DateTime now,
}) {
  if (entry.workerId != workerId) return RuleViolation.notYourEntry;
  if (entry.reversesId != null || reversed.contains(entry.id)) return RuleViolation.alreadyCorrected;
  if (now.toUtc().difference(entry.loggedAt) > undoAcceptedFor) return RuleViolation.tooOldToChange;
  return null;
}

/// May work be logged for [workDate]?
/// - never for the future (you log work that is done);
/// - never before the job started;
/// - workers: not into a payroll period the admin has closed (already paid).
///   Admins may, to fix mistakes.
/// (Whether the job is open and the worker assigned is checked separately.)
RuleViolation? checkWorkDate({
  required DateTime workDate,
  required DateTime today,
  required DateTime jobStart,
  required DateTime? payrollClosedThrough,
  required bool byAdmin,
}) {
  final day = dateOnly(workDate);
  if (day.isAfter(dateOnly(today))) return RuleViolation.workDateInFuture;
  if (day.isBefore(dateOnly(jobStart))) return RuleViolation.workDateBeforeJobStart;
  if (!byAdmin && payrollClosedThrough != null && !day.isAfter(dateOnly(payrollClosedThrough))) {
    return RuleViolation.payrollClosed;
  }
  return null;
}
