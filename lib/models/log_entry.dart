import 'package:production_tracker/domain/calculations.dart';

/// One production log entry: "worker X made N units of product Y for job Z".
///
/// The log is append-only. Entries are never changed or deleted:
/// - delete = a new "reversal" entry with the negative quantity ([reversesId] points to the original)
/// - edit   = a reversal + a new entry with the corrected quantity ([editedFromId] points to the original)
/// So the full history always adds up, and nobody can silently change pay.
///
/// Two dates: [workDate] = the day the work was DONE (what all daily totals,
/// earnings and forecasts use), [loggedAt] = the moment it was TYPED IN.
/// They differ when someone fills in an earlier day.
class LogEntry {
  LogEntry({
    required this.id,
    required this.jobId,
    required this.productId,
    required this.workerId,
    required this.quantity,
    required this.rateCents,
    required this.loggedAt,
    required this.synced,
    this.reversesId,
    this.editedFromId,
    this.batchId,
    DateTime? workDate,
    String? createdBy,
  })  : workDate = dateOnly(workDate ?? loggedAt.toLocal()),
        createdBy = createdBy ?? workerId;

  /// Created on the phone (a UUID), so re-sending the same entry
  /// to the server is harmless: the server recognises the ID.
  final String id;
  final String jobId;
  final String productId;
  final String workerId;

  /// Negative for reversals.
  final int quantity;

  /// The pay rate at the moment of logging (a snapshot), so later
  /// rate changes never alter past earnings.
  final int rateCents;

  /// When it was typed in. Stored in UTC; convert with `.toLocal()` for display.
  final DateTime loggedAt;

  /// The day the work was done (a local calendar date, no time).
  /// Defaults to the day it was logged.
  final DateTime workDate;

  /// Who typed it in: the worker themself, or an admin logging on their behalf.
  final String createdBy;

  /// Entries created together by "fill from a week" share this ID, so the
  /// whole batch can be undone at once. Null for single entries.
  final String? batchId;

  /// False while the entry waits on the phone to be uploaded (see UploadQueue).
  final bool synced;

  /// Set on a reversal: the entry it cancels.
  final String? reversesId;

  /// Set on a corrected entry created by an edit: the entry it replaces.
  final String? editedFromId;

  int get amountCents => quantity * rateCents;
}
