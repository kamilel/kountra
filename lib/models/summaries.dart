import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/pace_analysis.dart';
import 'package:production_tracker/domain/week_fill.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/product.dart';

// "Answers" the repository returns to screens.
// Screens ask a question ("what's on the worker's home screen?") and get
// a ready-made answer - they never add up raw log entries themselves.
// Later, Supabase calculates these with SQL; the screens don't change.

// =====================================================================
// Shared
// =====================================================================

/// What a job card in a list shows.
class JobCardData {
  const JobCardData({
    required this.jobId,
    required this.name,
    required this.status,
    required this.deadline,
    required this.progress,
    required this.myUnits,
    required this.myEarnedCents,
    this.closedAt,
    this.forecastStatus,
    this.expectedFinish,
    this.overTarget = 0,
  });

  final String jobId;
  final String name;
  final JobStatus status;
  final DateTime deadline;
  final DateTime? closedAt;

  /// 0.0 - 1.0, weighted by value (see calculations.dart).
  final double progress;

  /// For a worker: their own contribution. For an admin: the job's totals.
  final int myUnits;
  final int myEarnedCents;

  /// Admin only: forecast status and expected finish (null for workers).
  final ForecastStatus? forecastStatus;
  final DateTime? expectedFinish;

  /// Admin only: units produced beyond the targets, summed over products.
  final int overTarget;

  bool get isOpen => status == JobStatus.open;
}

/// A list of jobs split into open and closed.
class JobsData {
  const JobsData({required this.open, required this.closed});

  final List<JobCardData> open; // nearest deadline first
  final List<JobCardData> closed; // most recently closed first

  List<JobCardData> get all => [...open, ...closed];
}

/// One row in a breakdown list (by product, by job, by day, by worker...).
class BreakdownRow {
  const BreakdownRow({
    required this.id,
    required this.label,
    required this.units,
    required this.amountCents,
  });

  final String id;
  final String label;
  final int units;
  final int amountCents;
}

/// Totals for one day.
class DayTotal {
  const DayTotal({required this.date, required this.units, required this.amountCents});

  final DateTime date; // local date
  final int units;
  final int amountCents;
}

/// One log entry as shown in a list.
class EntryView {
  const EntryView({
    required this.id,
    required this.productName,
    required this.quantity,
    required this.rateCents,
    required this.loggedAt,
    required this.workDate,
    required this.synced,
    required this.edited,
    this.workerName,
    this.enteredByName,
    this.canCorrect = false,
  });

  final String id;
  final String productName;
  final int quantity;
  final int rateCents;
  final DateTime loggedAt; // UTC - when it was typed in
  final DateTime workDate; // the day the work was done

  /// True when it was typed in on a later day than the work was done.
  bool get filledLater => !isSameDay(workDate, loggedAt.toLocal());

  final bool synced;

  /// True if this entry replaced an earlier one (an admin correction).
  final bool edited;

  /// Shown in admin lists, where entries come from several workers.
  final String? workerName;

  /// Set when someone else (an admin) logged it on the worker's behalf.
  final String? enteredByName;

  /// Admin only: the entry can still be corrected.
  final bool canCorrect;

  int get amountCents => quantity * rateCents;
}

/// Earnings for a worker and period, optionally for one job.
class EarningsData {
  const EarningsData({
    required this.totalCents,
    required this.totalUnits,
    required this.byProduct,
    required this.byJob,
    required this.byDay,
  });

  final int totalCents;
  final int totalUnits;
  final List<BreakdownRow> byProduct; // largest amount first
  final List<BreakdownRow> byJob; // largest amount first

  /// Every day of the period up to today, including days with zero.
  final List<DayTotal> byDay;
}

// =====================================================================
// Worker
// =====================================================================

/// Everything on the worker's Home tab.
class WorkerHomeData {
  const WorkerHomeData({
    required this.earnedTodayCents,
    required this.earnedMonthCents,
    required this.unitsToday,
    required this.unitsThisMonth,
    required this.openJobCount,
    required this.recentJobs,
    required this.week,
    this.nearestDeadline,
  });

  final int earnedTodayCents;
  final int earnedMonthCents;
  final int unitsToday;
  final int unitsThisMonth;
  final int openJobCount;

  /// Monday to Sunday of the current week (future days have zeros).
  final List<DayTotal> week;

  /// The earliest deadline among the worker's open jobs.
  final DateTime? nearestDeadline;

  /// Up to 3 open jobs the worker logged to most recently.
  final List<JobCardData> recentJobs;
}

/// One product inside a job, with what has been produced.
class ProductProgress {
  const ProductProgress({
    required this.productId,
    required this.name,
    required this.rateCents,
    required this.target,
    required this.produced,
    required this.mine,
  });

  final String productId;
  final String name;
  final int rateCents;
  final int target;

  /// By all workers together.
  final int produced;

  /// By the signed-in worker (0 on admin screens).
  final int mine;

  int get overTarget => produced > target ? produced - target : 0;
}

/// Everything on the worker's job screen.
class WorkerJobDetail {
  const WorkerJobDetail({
    required this.jobId,
    required this.name,
    required this.status,
    required this.deadline,
    required this.progress,
    required this.products,
    required this.earnedTodayCents,
    required this.earnedTotalCents,
    required this.entries,
    required this.hasMoreEntries,
    required this.entryCount,
    required this.earliestWorkDate,
    this.closedAt,
  });

  final String jobId;
  final String name;
  final JobStatus status;
  final DateTime deadline;
  final DateTime? closedAt;
  final double progress;
  final List<ProductProgress> products;
  final int earnedTodayCents;
  final int earnedTotalCents;

  /// Newest first, limited (load more on request).
  final List<EntryView> entries;
  final bool hasMoreEntries;

  /// How many entries there are in total (not just the loaded page) -
  /// the number shown next to the entries heading.
  final int entryCount;

  /// The earliest day the worker may log work for on this job
  /// (job start, or after the last closed payroll month).
  final DateTime earliestWorkDate;

  bool get isOpen => status == JobStatus.open;
}

// =====================================================================
// Admin
// =====================================================================

enum AlertKind { paceDrop, overTarget }

/// Something on the dashboard that needs the admin's attention.
class AdminAlert {
  const AdminAlert.paceDrop({required this.workerId, required this.workerName, required this.dropFraction})
      : kind = AlertKind.paceDrop,
        jobId = null,
        jobName = null,
        productName = null,
        overBy = 0;

  const AdminAlert.overTarget({
    required this.jobId,
    required this.jobName,
    required this.productName,
    required this.overBy,
  })  : kind = AlertKind.overTarget,
        workerId = null,
        workerName = null,
        dropFraction = 0;

  final AlertKind kind;
  final String? workerId;
  final String? workerName;
  final double dropFraction;
  final String? jobId;
  final String? jobName;
  final String? productName;
  final int overBy;
}

/// Everything on the admin Home (dashboard) for the chosen filters.
class AdminDashboardData {
  const AdminDashboardData({
    required this.unitsProduced,
    required this.payoutCents,
    required this.openJobs,
    required this.jobsAtRisk,
    required this.byDay,
    required this.orderStatus,
    required this.workers,
    required this.alerts,
  });

  // Follow the period + job filters:
  final int unitsProduced;
  final int payoutCents;
  final List<DayTotal> byDay;
  final List<BreakdownRow> workers; // highest payout first

  // Current state (follow only the job filter):
  final int openJobs;
  final int jobsAtRisk;
  final List<JobCardData> orderStatus;
  final List<AdminAlert> alerts;
}

/// Everything on the admin's job screen.
class AdminJobDetail {
  const AdminJobDetail({
    required this.jobId,
    required this.name,
    required this.status,
    required this.startDate,
    required this.deadline,
    required this.forecast,
    required this.series,
    required this.products,
    required this.workers,
    required this.totalUnits,
    required this.totalPayoutCents,
    required this.entries,
    required this.hasMoreEntries,
    required this.entryCount,
    this.closedAt,
  });

  final String jobId;
  final String name;
  final JobStatus status;
  final DateTime startDate;
  final DateTime deadline;
  final DateTime? closedAt;
  final Forecast forecast;
  final List<ProgressPoint> series;
  final List<ProductProgress> products;
  final List<BreakdownRow> workers; // per worker on this job, highest payout first
  final int totalUnits;
  final int totalPayoutCents;
  final List<EntryView> entries;
  final bool hasMoreEntries;

  /// How many entries there are in total (not just the loaded page) -
  /// the number shown next to the entries heading.
  final int entryCount;

  bool get isOpen => status == JobStatus.open;
}

/// What the job form needs: choices, and (when editing) the current job.
class JobFormData {
  const JobFormData({
    required this.products,
    required this.workers,
    this.existing,
    this.producedByProduct = const {},
  });

  final List<Product> products; // active ones, plus any already in the job
  final List<Person> workers; // active workers, plus any already assigned
  final JobDraft? existing;
  final Map<String, int> producedByProduct;
}

/// A product in the admin's product list.
class ProductRow {
  const ProductRow({
    required this.product,
    required this.openJobCount,
    required this.unitsThisMonth,
  });

  final Product product;
  final int openJobCount;
  final int unitsThisMonth;
}

/// A job that contains a given product.
class ProductJobRow {
  const ProductJobRow({
    required this.jobId,
    required this.jobName,
    required this.status,
    required this.produced,
    required this.target,
  });

  final String jobId;
  final String jobName;
  final JobStatus status;
  final int produced;
  final int target;
}

/// Everything on the admin's product screen.
class ProductDetail {
  const ProductDetail({
    required this.product,
    required this.rateHistory,
    required this.jobs,
    required this.unitsThisMonth,
    required this.paidThisMonthCents,
    required this.unitsAllTime,
    required this.paidAllTimeCents,
  });

  final Product product;
  final List<RateChange> rateHistory; // newest first
  final List<ProductJobRow> jobs; // open first
  final int unitsThisMonth;
  final int paidThisMonthCents;
  final int unitsAllTime;
  final int paidAllTimeCents;
}

/// A person in the admin's Workers list.
class WorkerRow {
  const WorkerRow({
    required this.person,
    required this.openJobCount,
    required this.unitsThisMonth,
    required this.earnedThisMonthCents,
    required this.pace,
    this.lastWorkDate,
  });

  final Person person;
  final int openJobCount;
  final int unitsThisMonth;
  final int earnedThisMonthCents;
  final PaceInfo pace;

  /// Latest day this person logged work for; null if never.
  final DateTime? lastWorkDate;
}

/// What the "fill from a week" sheet shows: one row per weekday.
class WeekFillData {
  const WeekFillData({required this.days, required this.productNames});

  final List<FillDay> days;
  final Map<String, String> productNames; // productId -> name
}

/// Everything on the admin's worker screen (earnings are loaded separately).
class WorkerAdminDetail {
  const WorkerAdminDetail({required this.person, required this.jobs, required this.pace});

  final Person person;
  final JobsData jobs; // with the worker's own units and earnings per job
  final PaceInfo pace;
}
