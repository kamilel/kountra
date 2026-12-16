import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/pace_analysis.dart';
import 'package:production_tracker/domain/week_fill.dart';
import 'package:production_tracker/domain/working_days.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/product.dart';

Matcher throwsRule(RuleViolation v) => throwsA(isA<RuleException>().having((e) => e.violation, 'violation', v));

DateTime d(int y, int m, int day) => DateTime(y, m, day);

LogEntry made(DateTime day, int qty, {String product = 'napkin', String? reverses}) => LogEntry(
      id: 'e-${day.toIso8601String()}-$product-$qty-${reverses ?? ''}',
      jobId: 'j1',
      productId: product,
      workerId: 'w1',
      quantity: qty,
      rateCents: 10,
      loggedAt: DateTime(2026, 11, 20, 18).toUtc(), // typed in later...
      workDate: day, // ...for this day
      synced: true,
      reversesId: reverses,
    );

void main() {
  group('work date rules', () {
    final today = d(2026, 11, 18); // a Wednesday
    final start = d(2026, 11, 2);
    final closed = d(2026, 10, 31);

    RuleViolation? check(DateTime day, {bool admin = false}) => checkWorkDate(
          workDate: day,
          today: today,
          jobStart: start,
          payrollClosedThrough: closed,
          byAdmin: admin,
        );

    test('today and earlier days of an open month are fine', () {
      expect(check(today), isNull);
      expect(check(d(2026, 11, 3)), isNull);
    });

    test('never in the future, never before the job started', () {
      expect(check(d(2026, 11, 19)), RuleViolation.workDateInFuture);
      expect(check(d(2026, 11, 1)), RuleViolation.workDateBeforeJobStart);
    });

    test('a closed payroll month is closed for workers, not for admins', () {
      RuleViolation? onClosedDay({required bool admin}) => checkWorkDate(
            workDate: d(2026, 10, 30),
            today: today,
            jobStart: d(2026, 10, 1),
            payrollClosedThrough: closed,
            byAdmin: admin,
          );
      expect(onClosedDay(admin: false), RuleViolation.payrollClosed);
      expect(onClosedDay(admin: true), isNull);
    });

    test('work for an earlier day is paid at that day\'s rate', () {
      final history = [
        RateChange(rateCents: 80, from: d(2026, 10, 1)),
        RateChange(rateCents: 85, from: d(2026, 11, 10)),
      ];
      expect(rateOn(d(2026, 11, 9), history: history, currentRateCents: 85), 80);
      expect(rateOn(d(2026, 11, 10), history: history, currentRateCents: 85), 85);
    });
  });

  group('fill from a week (plan)', () {
    final today = d(2026, 11, 18); // Wednesday
    final lastWeek = d(2026, 11, 9); // Monday of the previous week
    final thisWeek = d(2026, 11, 16);
    final entries = [
      made(d(2026, 11, 9), 40), // Mon
      made(d(2026, 11, 10), 30), // Tue
      made(d(2026, 11, 11), 20), // Wed
      made(d(2026, 11, 14), 10), // Sat (weekend work)
      made(d(2026, 11, 16), 5), // this Monday: already logged
      // Tuesday last week was corrected to zero: nothing left to copy.
      made(d(2026, 11, 10), -30, reverses: 'x'),
    ];

    final plan = planWeekFill(
      sourceWeek: lastWeek,
      targetWeek: thisWeek,
      entries: entries,
      today: today,
      jobStart: d(2026, 11, 2),
      payrollClosedThrough: d(2026, 10, 31),
      byAdmin: false,
    );
    FillDay day(int i) => plan[i];

    test('weekday maps to the same weekday', () {
      expect(plan.length, 7);
      expect(day(2).sourceDate, d(2026, 11, 11));
      expect(day(2).targetDate, d(2026, 11, 18));
      expect(day(2).quantities, {'napkin': 20});
    });

    test('already logged, nothing to copy and future days are blocked', () {
      expect(day(0).block, FillBlock.alreadyLogged); // Mon
      expect(day(1).block, FillBlock.nothingToCopy); // Tue (net zero)
      expect(day(2).block, FillBlock.none); // Wed = today
      expect(day(3).block, FillBlock.future); // Thu
    });

    test('only fillable working days are ticked automatically', () {
      expect(day(2).preTicked, isTrue);
      expect(plan.where((x) => x.preTicked).length, 1);
    });

    test('weeks start on Monday', () {
      expect(weekStart(d(2026, 11, 22)), d(2026, 11, 16)); // Sunday -> Monday before
      expect(weekStart(d(2026, 11, 16)), d(2026, 11, 16));
    });
  });

  group('pace with weekly logging', () {
    test('skipped (not yet filled) days are left out, not counted as zero', () {
      final now = DateTime(2026, 11, 20, 12); // Friday
      final days = workingDaysBefore(now, 20); // newest first
      final pace = analysePace(
        workerEntries: [
          for (var i = 0; i < days.length; i++)
            if (i != 1 && i != 2) made(days[i], 100), // two recent days not logged
        ],
        rateCentsByProduct: const {'napkin': 10},
        now: now,
      );
      expect(pace.isDrop, isFalse);
      expect(pace.recentCentsPerDay, 1000); // 100 units x 10 cents on the days worked
    });

    test('a real slowdown on the days worked is still flagged', () {
      final now = DateTime(2026, 11, 20, 12);
      final days = workingDaysBefore(now, 20);
      final pace = analysePace(
        workerEntries: [for (var i = 0; i < days.length; i++) made(days[i], i < 5 ? 40 : 100)],
        rateCentsByProduct: const {'napkin': 10},
        now: now,
      );
      expect(pace.isDrop, isTrue);
    });

    test('days not filled in yet do not look like a slowdown', () {
      final now = DateTime(2026, 11, 20, 12); // Friday
      // Worked normally until last Friday, then logged nothing this week (yet).
      final days = workingDaysBefore(d(2026, 11, 14), 20);
      final pace = analysePace(
        workerEntries: [for (final day in days) made(day, 100)],
        rateCentsByProduct: const {'napkin': 10},
        now: now,
      );
      expect(pace.hasHistory, isTrue);
      expect(pace.isDrop, isFalse);
    });
  });

  group('demo repository', () {
    DemoRepository fresh() => DemoRepository(latency: Duration.zero);

    test('logging for an earlier day keeps that day and its rate', () async {
      final repo = fresh();
      final today = dateOnly(DateTime.now());
      final day = DateTime(today.year, today.month, today.day - 18); // before the pillowcase rate change
      final entry = await repo.logUnits(
        jobId: 'j-hotel',
        productId: 'p-pillowcase',
        workerId: 'u-rasa',
        quantity: 5,
        workDate: day,
      );
      expect(entry.workDate, day);
      expect(entry.rateCents, 80); // the old rate, not today's 85
      expect(entry.createdBy, 'u-rasa');
    });

    test('future days are refused; an admin may log for a worker', () async {
      final repo = fresh();
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(
        repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 1, workDate: tomorrow),
        throwsRule(RuleViolation.workDateInFuture),
      );
      final byAdmin = await repo.logUnits(
        jobId: 'j-hotel',
        productId: 'p-napkin',
        workerId: 'u-jonas',
        quantity: 2,
        createdBy: 'u-admin',
      );
      expect(byAdmin.createdBy, 'u-admin');
      // A worker can't log on someone else's behalf.
      expect(
        repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 1, createdBy: 'u-rasa'),
        throwsRule(RuleViolation.notYourEntry),
      );
    });

    test('payroll: last month can be closed, the current one cannot', () async {
      final repo = fresh();
      final before = await repo.payrollClosedThrough();
      await repo.closeNextPayrollMonth(); // last month: ended
      final after = await repo.payrollClosedThrough();
      expect(after!.isAfter(before!), isTrue);
      expect(repo.closeNextPayrollMonth(), throwsRule(RuleViolation.payrollMonthNotOver)); // this month
    });

    test('fill the days Jonas missed, then undo the whole batch', () async {
      final repo = fresh();
      final missed = workingDaysBefore(DateTime.now(), 2).toSet(); // the demo gap
      final target = weekStart(missed.first);
      final source = DateTime(target.year, target.month, target.day - 7);

      final plan = await repo.weekFillPlan(
        jobId: 'j-hotel',
        workerId: 'u-jonas',
        actingUserId: 'u-jonas',
        sourceWeek: source,
        targetWeek: target,
      );
      final fillable = plan.days.where((x) => x.canFill && missed.contains(x.targetDate)).toList();
      if (fillable.isEmpty) return; // e.g. the source days were holidays

      final batchId = await repo.fillFromWeek(
        jobId: 'j-hotel',
        workerId: 'u-jonas',
        actingUserId: 'u-jonas',
        sourceWeek: source,
        targetDays: [for (final x in fillable) x.targetDate],
      );

      final again = await repo.weekFillPlan(
        jobId: 'j-hotel',
        workerId: 'u-jonas',
        actingUserId: 'u-jonas',
        sourceWeek: source,
        targetWeek: target,
      );
      for (final x in fillable) {
        expect(again.days.firstWhere((y) => y.targetDate == x.targetDate).block, FillBlock.alreadyLogged);
      }

      await repo.undoBatch(batchId: batchId, actingUserId: 'u-jonas');
      final undone = await repo.weekFillPlan(
        jobId: 'j-hotel',
        workerId: 'u-jonas',
        actingUserId: 'u-jonas',
        sourceWeek: source,
        targetWeek: target,
      );
      for (final x in fillable) {
        expect(undone.days.firstWhere((y) => y.targetDate == x.targetDate).canFill, isTrue);
      }
    });
  });
}
