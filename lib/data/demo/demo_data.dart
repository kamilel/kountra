import 'dart:math' as math;

import 'package:production_tracker/data/engine/engine_data.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/ids.dart';
import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/product.dart';

/// Realistic made-up data for the demo, tests and offline mode, generated
/// relative to today so dates always look current.
///
/// The story it tells:
/// - Hotel Order A:      on track
/// - Restaurant Order B: at risk - tight deadline, and Tomas slowed down this week
/// - Café Uniforms:      early, on track
/// - Banquet job:        deliberately very long job and product names, to test layouts
/// - Two closed jobs in the history
/// - Pillowcase rate went up from 0.80 to 0.85 € 15 days ago: older entries keep 0.80
/// - Tomas's output dropped by about half this week -> "needs attention"
/// - Jonas hasn't logged the 2 working days before today yet -> something to
///   try "fill from a week" on (his pace is NOT flagged for it)
EngineData buildDemoData(DateTime now) => _SeedBuilder(now).build();

/// Demo only: every demo account uses this PIN.
const demoPin = '123456';

class _SeedBuilder {
  _SeedBuilder(this.now) : today = dateOnly(now);

  final DateTime now;
  final DateTime today;

  /// Days Jonas "forgot" to log (demo for filling in missed days).
  late final Set<DateTime> _jonasNotLoggedYet = workingDaysBefore(today, 2).toSet();
  final _random = math.Random(7); // fixed seed: same numbers every run
  final _entries = <LogEntry>[];
  late final Map<String, List<RateChange>> _history;

  static const _people = <Person>[
    Person(id: 'u-admin', fullName: 'Ona Stankevičienė', username: 'admin', role: Role.admin, phone: '+370 600 00001'),
    Person(id: 'u-jonas', fullName: 'Jonas Petraitis', username: 'jonas', role: Role.worker, phone: '+370 600 00002'),
    Person(id: 'u-rasa', fullName: 'Rasa Kazlauskienė', username: 'rasa', role: Role.worker, phone: '+370 600 00003'),
    Person(id: 'u-tomas', fullName: 'Tomas Jonaitis', username: 'tomas', role: Role.worker, phone: '+370 600 00004'),
    Person(id: 'u-egle', fullName: 'Eglė Eglaitė', username: 'egle', role: Role.worker, phone: '+370 600 00005'),
    Person(
      id: 'u-vytautas',
      fullName: 'Vytautas Žemaitis',
      username: 'vytautas',
      role: Role.worker,
      phone: '+370 600 00006',
      active: false,
    ),
  ];

  static const _products = <Product>[
    Product(id: 'p-napkin', name: 'Napkin', rateCents: 12),
    Product(id: 'p-pillowcase', name: 'Pillowcase', rateCents: 85),
    Product(id: 'p-tablecloth', name: 'Tablecloth', rateCents: 140),
    Product(id: 'p-apron', name: 'Apron', rateCents: 95),
    Product(id: 'p-duvet', name: 'Duvet cover', rateCents: 210),
    Product(id: 'p-bathrobe', name: 'Bathrobe', rateCents: 180),
    Product(
      id: 'p-banquet-napkin',
      name: 'Embroidered banquet napkin with hemstitch border (large)',
      rateCents: 35,
    ),
    Product(id: 'p-curtain', name: 'Curtain panel', rateCents: 160, archived: true),
  ];

  EngineData build() {
    _history = {
      for (final p in _products) p.id: [RateChange(rateCents: p.rateCents, from: _day(-120))],
    };
    // Pillowcase rate change, to show that old entries keep their old rate.
    _history['p-pillowcase'] = [
      RateChange(rateCents: 80, from: _day(-120)),
      RateChange(rateCents: 85, from: _day(-15)),
    ];

    final jobs = <Job>[
      _openJob(
        id: 'j-hotel',
        name: 'Hotel Order A',
        startDaysAgo: 20,
        deadlineInDays: 21,
        targets: {'p-napkin': 2000, 'p-pillowcase': 500},
        plan: {
          'u-jonas': {'p-napkin': 55},
          'u-rasa': {'p-pillowcase': 20, 'p-napkin': 25},
        },
      ),
      _openJob(
        id: 'j-restaurant',
        name: 'Restaurant Order B',
        startDaysAgo: 20,
        deadlineInDays: 6,
        targets: {'p-tablecloth': 300, 'p-napkin': 800},
        plan: {
          'u-jonas': {'p-tablecloth': 8},
          'u-tomas': {'p-napkin': 50, 'p-tablecloth': 6},
        },
      ),
      _openJob(
        id: 'j-cafe',
        name: 'Café Uniforms',
        startDaysAgo: 8,
        deadlineInDays: 25,
        targets: {'p-apron': 220},
        plan: {
          'u-rasa': {'p-apron': 5},
          'u-egle': {'p-apron': 7},
          'u-jonas': {'p-apron': 3},
        },
      ),
      _openJob(
        id: 'j-banquet',
        name: 'Grand Riverside Conference Hotel – Banquet Linen Set',
        startDaysAgo: 3,
        deadlineInDays: 40,
        targets: {'p-banquet-napkin': 400, 'p-tablecloth': 60},
        plan: {
          'u-jonas': {'p-banquet-napkin': 16},
          'u-egle': {'p-tablecloth': 6},
        },
      ),
      _closedJob(
        id: 'j-guesthouse',
        name: 'Guesthouse Linen',
        startDaysAgo: 45,
        closedDaysAgo: 6,
        deadlineDaysAgo: 4,
        plan: {
          'u-jonas': {'p-duvet': 3, 'p-pillowcase': 5},
          'u-egle': {'p-duvet': 5},
        },
      ),
      _closedJob(
        id: 'j-spa',
        name: 'Spa Bathrobes',
        startDaysAgo: 60,
        closedDaysAgo: 30,
        deadlineDaysAgo: 28,
        plan: {
          'u-rasa': {'p-bathrobe': 4},
          'u-tomas': {'p-bathrobe': 3},
        },
      ),
    ];

    _entries.sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return EngineData(
      people: List.of(_people),
      products: List.of(_products),
      rateHistory: _history,
      jobs: jobs,
      entries: List.of(_entries),
      pins: {for (final p in _people) p.id: demoPin},
      // Demo: months up to two months ago are paid and closed, so last month
      // is still open (workers can fill it) and "Close <last month>" can be shown.
      payrollClosedThrough: DateTime(today.year, today.month - 1, 0),
    );
  }

  /// A date relative to today. Built from parts (not by subtracting hours)
  /// so daylight-saving changes can't shift the date.
  DateTime _day(int offset) => DateTime(today.year, today.month, today.day + offset);

  Job _openJob({
    required String id,
    required String name,
    required int startDaysAgo,
    required int deadlineInDays,
    required Map<String, int> targets,
    required Map<String, Map<String, int>> plan,
  }) {
    _generate(jobId: id, from: _day(-startDaysAgo), until: today, plan: plan, caps: targets);
    return Job(
      id: id,
      name: name,
      startDate: _day(-startDaysAgo),
      deadline: _day(deadlineInDays),
      status: JobStatus.open,
      items: [for (final t in targets.entries) JobItem(productId: t.key, target: t.value)],
      workerIds: plan.keys.toList(),
    );
  }

  Job _closedJob({
    required String id,
    required String name,
    required int startDaysAgo,
    required int closedDaysAgo,
    required int deadlineDaysAgo,
    required Map<String, Map<String, int>> plan,
  }) {
    // For finished jobs, the target is simply what was produced.
    final produced = _generate(jobId: id, from: _day(-startDaysAgo), until: _day(-closedDaysAgo), plan: plan);
    return Job(
      id: id,
      name: name,
      startDate: _day(-startDaysAgo),
      deadline: _day(-deadlineDaysAgo),
      closedAt: _day(-closedDaysAgo),
      status: JobStatus.closed,
      items: [for (final p in produced.entries) JobItem(productId: p.key, target: p.value)],
      workerIds: plan.keys.toList(),
    );
  }

  /// Creates log entries for each working day between [from] and [until]
  /// (inclusive) and returns the units produced per product.
  Map<String, int> _generate({
    required String jobId,
    required DateTime from,
    required DateTime until,
    required Map<String, Map<String, int>> plan,
    Map<String, int>? caps,
  }) {
    final produced = <String, int>{};

    for (var day = from; !day.isAfter(until); day = DateTime(day.year, day.month, day.day + 1)) {
      final isToday = isSameDay(day, today);

      // Weekends are days off - except today, so the demo always has fresh entries.
      if (!isToday && day.weekday >= DateTime.saturday) continue;

      for (final worker in plan.entries) {
        if (worker.key == 'u-jonas' && _jonasNotLoggedYet.contains(day)) continue;
        for (final product in worker.value.entries) {
          var qty = (_vary(product.value) * _paceFactor(worker.key, day)).round();
          if (isToday) qty = (qty / 2).round(); // the day is still in progress

          final cap = caps?[product.key];
          if (cap != null) qty = math.min(qty, cap - (produced[product.key] ?? 0));
          if (qty <= 0) continue;

          produced[product.key] = (produced[product.key] ?? 0) + qty;
          _entries.add(LogEntry(
            id: newId(),
            jobId: jobId,
            productId: product.key,
            workerId: worker.key,
            quantity: qty,
            rateCents: _rateOn(product.key, day), // the rate valid on that day
            loggedAt: _timeOn(day, isToday).toUtc(),
            synced: true,
          ));
        }
      }
    }
    return produced;
  }

  /// Daily output varies a little around the base number.
  int _vary(int base) => math.max(1, base + _random.nextInt(base ~/ 2 + 1) - base ~/ 4);

  /// Tomas works at under half his usual pace during the last week
  /// (shows up as an "unusual drop in pace" on the admin dashboard).
  double _paceFactor(String workerId, DateTime day) =>
      workerId == 'u-tomas' && daysBetween(day, today) < 8 ? 0.45 : 1.0;

  DateTime _timeOn(DateTime day, bool isToday) {
    if (!isToday) {
      return DateTime(day.year, day.month, day.day, 8 + _random.nextInt(8), _random.nextInt(60));
    }
    // Today: a time in the last few hours, but never before midnight.
    final t = now.subtract(Duration(minutes: 15 + _random.nextInt(180)));
    return isSameDay(t, now) ? t : DateTime(now.year, now.month, now.day, 0, 1);
  }

  int _rateOn(String productId, DateTime day) {
    final changes = _history[productId]!;
    var rate = changes.first.rateCents;
    for (final change in changes) {
      if (!change.from.isAfter(day)) rate = change.rateCents;
    }
    return rate;
  }
}
