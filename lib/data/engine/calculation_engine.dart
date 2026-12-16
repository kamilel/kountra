import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:production_tracker/data/engine/engine_data.dart';
import 'package:production_tracker/data/repository.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/ids.dart';
import 'package:production_tracker/domain/pace_analysis.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/domain/week_fill.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/product.dart';
import 'package:production_tracker/models/summaries.dart';

part 'engine_admin.dart';
part 'engine_payroll.dart';
part 'engine_people.dart';
part 'engine_products.dart';
part 'engine_views.dart';
part 'engine_worker.dart';

/// The calculation engine: answers every screen's question (totals,
/// earnings, progress, forecasts, pace) and checks every business rule,
/// on data held in memory ([EngineData]).
///
/// Used in two ways:
/// - SupabaseRepository downloads the database into EngineData and lets this
///   engine calculate the answers and check the rules before sending a change;
/// - DemoRepository fills it with made-up data (tests, offline demo).
///
/// It behaves like a real repository on purpose:
/// - answers are Futures, optionally after a delay ([latency]), so loading
///   states are visible and tested;
/// - it throws RuleException with the same rule names as the database.
class CalculationEngine extends _EngineBase
    with _EngineViews, _WorkerEngine, _PayrollEngine, _AdminEngine, _ProductsEngine, _PeopleEngine
    implements Repository {
  CalculationEngine(super.data, {super.latency});

  // =====================================================================
  // Sign in
  // =====================================================================

  @override
  Future<Person?> signIn(String username, String pin) => _respond<Person?>(() {
        final name = username.trim().toLowerCase();
        for (final person in _data.people) {
          if (person.username == name && person.active) {
            return _data.pins[person.id] == pin.trim() ? person : null;
          }
        }
        return null;
      });

  /// Nothing is remembered between app starts here (SupabaseRepository does that).
  @override
  Future<Person?> restoreSession() async => null;

  @override
  Future<void> signOut() async {}

  /// The data is already here in memory: just redraw the screens.
  @override
  Future<void> refresh() async => notifyListeners();
}

/// What every part of the engine shares: the data, answering after the
/// [latency], and the lookup and rule helpers.
abstract class _EngineBase extends ChangeNotifier implements Repository {
  _EngineBase(this._data, {this.latency = Duration.zero});

  final Duration latency;
  final EngineData _data;

  /// The data this engine works on. SupabaseRepository reads it to find the
  /// entries a write just added, so it can send exactly those to the server.
  EngineData get data => _data;

  Future<T> _respond<T>(T Function() answer) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return answer();
  }

  // =====================================================================
  // Lookups and shared helpers
  // =====================================================================

  /// Current rates - used to WEIGHT products for progress and forecasts.
  /// (Pay always uses the rate stored on each entry.)
  Map<String, int> get _rates => {for (final p in _data.products) p.id: p.rateCents};

  Product? _productOrNull(String id) {
    for (final p in _data.products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Product _product(String id) => _productOrNull(id)!;

  Job? _job(String id) {
    for (final job in _data.jobs) {
      if (job.id == id) return job;
    }
    return null;
  }

  Person? _person(String id) {
    for (final p in _data.people) {
      if (p.id == id) return p;
    }
    return null;
  }

  LogEntry? _entry(String id) {
    for (final e in _data.entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  String _personName(String id) => _person(id)?.fullName ?? id;

  /// Earliest day a WORKER may log for on [job]: the job start, or the day
  /// after the last closed payroll month, whichever is later.
  DateTime _earliestFor(Job job) {
    final closed = _data.payrollClosedThrough;
    final afterClosed = closed == null ? null : DateTime(closed.year, closed.month, closed.day + 1);
    final start = dateOnly(job.startDate);
    return afterClosed != null && afterClosed.isAfter(start) ? afterClosed : start;
  }

  bool _isAdmin(String personId) => _person(personId)?.role == Role.admin;

  /// The rate that applied on [day]: work logged for an earlier day is paid
  /// at that day's rate (rate history), not today's.
  int _rateOn(String productId, DateTime day) => rateOn(
        day,
        history: _data.rateHistory[productId] ?? const <RateChange>[],
        currentRateCents: _product(productId).rateCents,
      );

  /// The checks shared by EVERY way of logging (by hand, fill from a week,
  /// admin on a worker's behalf), so they can never drift apart.
  void _checkCanLog({required Job job, required String workerId, required String createdBy, required DateTime workDate}) {
    final byAdmin = _isAdmin(createdBy);
    if (!byAdmin && createdBy != workerId) throw const RuleException(RuleViolation.notYourEntry);
    if (!job.workerIds.contains(workerId)) throw const RuleException(RuleViolation.notAssigned);
    if (!job.isOpen && !byAdmin) throw const RuleException(RuleViolation.jobClosed);
    final dateProblem = checkWorkDate(
      workDate: workDate,
      today: DateTime.now(),
      jobStart: job.startDate,
      payrollClosedThrough: _data.payrollClosedThrough,
      byAdmin: byAdmin,
    );
    if (dateProblem != null) throw RuleException(dateProblem);
  }

  List<LogEntry> _jobEntries(String jobId) => _data.entries.where((e) => e.jobId == jobId).toList();

  /// Units made on a job, per product: everything in the log, plus (on a
  /// worker's phone) the colleagues' totals - see [EngineData.teamUnits].
  Map<String, int> _produced(String jobId) {
    final produced = unitsByProduct(_jobEntries(jobId));
    for (final team in (_data.teamUnits[jobId] ?? const <String, int>{}).entries) {
      produced[team.key] = (produced[team.key] ?? 0) + team.value;
    }
    return produced;
  }

  List<LogEntry> _personEntries(String personId) => _data.entries.where((e) => e.workerId == personId).toList();

  List<Job> _assignedJobs(String workerId) => _data.jobs.where((j) => j.workerIds.contains(workerId)).toList();

  Forecast _forecast(Job job, List<LogEntry> jobEntries) => forecastJob(
        items: job.items,
        rateCentsByProduct: _rates,
        entries: jobEntries,
        startDate: job.startDate,
        deadline: job.deadline,
        now: DateTime.now(),
      );

  PaceInfo _pace(String personId) =>
      analysePace(workerEntries: _personEntries(personId), rateCentsByProduct: _rates, now: DateTime.now());

  LogEntry _reversalOf(LogEntry original) => LogEntry(
        id: newId(),
        jobId: original.jobId,
        productId: original.productId,
        workerId: original.workerId,
        quantity: -original.quantity,
        rateCents: original.rateCents,
        loggedAt: DateTime.now().toUtc(),
        workDate: original.workDate, // cancels the work on the SAME day
        synced: true,
        reversesId: original.id,
      );

  void _replace<T>(List<T> list, bool Function(T item) where, T replacement) {
    final index = list.indexWhere(where);
    if (index < 0) throw const RuleException(RuleViolation.notFound);
    list[index] = replacement;
  }
}

/// Lists show the latest WORK first; same day -> latest typed first.
int _newestWorkFirst(LogEntry a, LogEntry b) {
  final byDay = b.workDate.compareTo(a.workDate);
  return byDay != 0 ? byDay : b.loggedAt.compareTo(a.loggedAt);
}
