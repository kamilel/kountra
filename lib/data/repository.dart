import 'package:flutter/foundation.dart';

import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/summaries.dart';

/// The ONE door screens use to get data. Screens only know this interface,
/// never where the data actually comes from.
///
///   DemoRepository      - made-up data in memory (tests, demo without internet)
///   SupabaseRepository  - the real database (log entries made without a
///                         connection wait in an upload queue on the phone)
///
/// Every method is async (returns a Future): real data takes time to arrive
/// and can fail, so screens are built to show loading and error states.
///
/// The repository is also [Listenable]: it notifies listeners whenever data
/// changes (a new log entry, a sync, an admin edit). Screens reload only then -
/// they never poll and never recalculate on every redraw.
///
/// Actions that break a business rule throw a RuleException (domain/errors.dart).
abstract class Repository implements Listenable {
  // ---------------- sign in ----------------

  /// Returns the person if the username and PIN match and the account is active.
  Future<Person?> signIn(String username, String pin);

  /// The person still signed in from the last time the app ran (a real
  /// login is remembered on the phone), or null.
  Future<Person?> restoreSession();

  Future<void> signOut();

  /// Pull-to-refresh: get the latest data, then every screen redraws.
  Future<void> refresh();

  // ---------------- worker ----------------

  Future<WorkerHomeData> workerHome(String workerId);

  /// The worker's assigned jobs (with their own units and earnings per job).
  Future<JobsData> workerJobs(String workerId);

  /// Null if the job doesn't exist or isn't assigned to the worker.
  Future<WorkerJobDetail?> workerJobDetail({
    required String jobId,
    required String workerId,
    int entryLimit = 20,
  });

  /// Adds a log entry. The current product rate is stored on the entry.
  /// Logs finished units. [workDate] = the day the work was done (default:
  /// today). [createdBy] = who is typing it in (default: the worker; an admin
  /// may log on a worker's behalf - admins may also use closed jobs and
  /// closed payroll months).
  Future<LogEntry> logUnits({
    required String jobId,
    required String productId,
    required String workerId,
    required int quantity,
    DateTime? workDate,
    String? createdBy,
  });

  /// "Fill from a week": what would be copied from [sourceWeek] into
  /// [targetWeek] (any day inside each week), one row per weekday.
  Future<WeekFillData> weekFillPlan({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required DateTime targetWeek,
  });

  /// Copies the ticked [targetDays] from [sourceWeek], recalculating the
  /// plan here (the server decides quantities, not the phone). Returns the
  /// batch ID, used for Undo.
  Future<String> fillFromWeek({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required List<DateTime> targetDays,
  });

  /// Undo for a whole fill batch, right after filling, by whoever filled it.
  Future<void> undoBatch({required String batchId, required String actingUserId});

  /// Cancels the worker's own entry right after logging it (adds a reversal).
  Future<void> undoEntry({required String entryId, required String workerId});

  /// A worker's earnings for a period, optionally for one job only.
  /// Used by the worker's Earnings tab and by the admin's worker screen.
  Future<EarningsData> workerEarnings({
    required String workerId,
    required DateRange period,
    String? jobId,
  });

  // ---------------- admin: dashboard ----------------

  Future<AdminDashboardData> adminDashboard({required DateRange period, String? jobId});

  // ---------------- admin: jobs ----------------

  /// All jobs, with job totals and the forecast status.
  Future<JobsData> adminJobs();

  Future<AdminJobDetail?> adminJobDetail({required String jobId, int entryLimit = 20});

  /// Choices for the job form, and the current values when [jobId] is given.
  Future<JobFormData> jobFormData({String? jobId});

  /// Returns the new job's id.
  Future<String> createJob(JobDraft draft);

  Future<void> updateJob(String jobId, JobDraft draft);

  Future<void> setJobOpen(String jobId, {required bool open});

  /// Admin correction of any entry: [newQuantity] 0 removes it.
  /// Nothing is overwritten - a reversal (and a corrected entry) are added.
  Future<void> correctEntry({required String entryId, required int newQuantity});

  // ---------------- admin: payroll ----------------

  /// The last day of the last closed payroll month (null = none closed).
  /// Workers can't log work for days up to and including this date.
  Future<DateTime?> payrollClosedThrough();

  /// Closes the next payroll month (the one after the last closed one).
  /// Only a month that has fully ended can be closed.
  Future<void> closeNextPayrollMonth();

  // ---------------- admin: products ----------------

  Future<List<ProductRow>> adminProducts();

  Future<ProductDetail?> productDetail(String productId);

  Future<String> createProduct({required String name, required int rateCents});

  /// A new rate applies to entries logged from now on.
  Future<void> updateProduct(String productId, {required String name, required int rateCents});

  Future<void> setProductArchived(String productId, {required bool archived});

  // ---------------- admin: people ----------------

  Future<List<WorkerRow>> adminWorkers();

  Future<WorkerAdminDetail?> workerAdminDetail(String personId);

  Future<String> createPerson(PersonDraft draft);

  Future<void> updatePerson(String personId, PersonDraft draft, {required String actingAdminId});

  Future<void> setPersonActive(String personId, {required bool active, required String actingAdminId});
}
