import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/summaries.dart';

Matcher throwsRule(RuleViolation v) => throwsA(isA<RuleException>().having((e) => e.violation, 'violation', v));

DemoRepository fresh() => DemoRepository(latency: Duration.zero);

void main() {
  group('worker: reading', () {
    final repo = fresh();

    test('sign in with the demo PIN; inactive people cannot sign in', () async {
      final jonas = await repo.signIn('Jonas ', '123456'); // case and spaces don't matter
      expect(jonas?.role, Role.worker);
      expect(await repo.signIn('admin', '123456'), isNotNull);
      expect(await repo.signIn('jonas', '0000'), isNull);
      expect(await repo.signIn('vytautas', '123456'), isNull); // deactivated
    });

    test('worker home has sensible numbers', () async {
      final home = await repo.workerHome('u-jonas');
      expect(home.openJobCount, 4);
      expect(home.recentJobs.length, 4); // all four open jobs were worked on recently
      expect(home.earnedMonthCents, greaterThanOrEqualTo(home.earnedTodayCents));
      expect(home.week.length, 7); // Monday..Sunday
      expect(home.week.first.date.weekday, DateTime.monday);
      expect(home.nearestDeadline, isNotNull);
    });

    test('worker only sees assigned jobs, open sorted by deadline', () async {
      final jobs = await repo.workerJobs('u-jonas');
      expect(jobs.open.map((j) => j.jobId), ['j-restaurant', 'j-hotel', 'j-cafe', 'j-banquet']);
      expect(jobs.closed.map((j) => j.jobId), ['j-guesthouse']);
      expect(jobs.closed.single.progress, 1.0);
      expect(jobs.open.first.forecastStatus, isNull); // workers don't get the forecast
    });

    test('job detail only for assigned workers; entries are paged', () async {
      expect(await repo.workerJobDetail(jobId: 'j-spa', workerId: 'u-jonas'), isNull);
      final detail = await repo.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas', entryLimit: 5);
      expect(detail!.entries.length, 5);
      expect(detail.hasMoreEntries, isTrue);
      // The count shown is the TOTAL, not just the loaded page.
      final all = await repo.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas', entryLimit: 10000);
      expect(detail.entryCount, all!.entries.length);
      expect(detail.entryCount, greaterThan(5));
    });

    test('old entries keep the rate valid when they were logged (rate snapshot)', () async {
      final detail = await repo.workerJobDetail(jobId: 'j-hotel', workerId: 'u-rasa', entryLimit: 1000);
      final pillowcaseRates = detail!.entries.where((e) => e.productName == 'Pillowcase').map((e) => e.rateCents).toSet();
      expect(pillowcaseRates, containsAll([80, 85]));
    });
  });

  group('worker: logging and undo', () {
    late DemoRepository repo;
    setUp(() => repo = fresh());

    Future<int> earned() async => (await repo.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas'))!.earnedTotalCents;

    test('logging stores the rate snapshot, raises earnings and notifies screens', () async {
      var notified = 0;
      repo.addListener(() => notified++);
      final before = await earned();
      final entry = await repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 50);
      expect(entry.amountCents, 600);
      expect(await earned(), before + 600);
      expect(notified, 1);
    });

    test('undo right after logging brings earnings back, once', () async {
      final before = await earned();
      final entry = await repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 50);
      await repo.undoEntry(entryId: entry.id, workerId: 'u-jonas');
      expect(await earned(), before);
      expect(repo.undoEntry(entryId: entry.id, workerId: 'u-jonas'), throwsRule(RuleViolation.alreadyCorrected));
    });

    test('older entries cannot be undone by the worker', () async {
      final detail = await repo.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas');
      expect(
        repo.undoEntry(entryId: detail!.entries.last.id, workerId: 'u-jonas'),
        throwsRule(RuleViolation.tooOldToChange),
      );
    });

    test('logging rules', () async {
      expect(
        repo.logUnits(jobId: 'j-guesthouse', productId: 'p-duvet', workerId: 'u-jonas', quantity: 1),
        throwsRule(RuleViolation.jobClosed),
      );
      expect(
        repo.logUnits(jobId: 'j-spa', productId: 'p-bathrobe', workerId: 'u-jonas', quantity: 1),
        throwsRule(RuleViolation.notAssigned),
      );
      expect(
        repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 99999),
        throwsRule(RuleViolation.quantityTooLarge),
      );
      final rasas = await repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-rasa', quantity: 3);
      expect(repo.undoEntry(entryId: rasas.id, workerId: 'u-jonas'), throwsRule(RuleViolation.notYourEntry));
    });
  });

  group('earnings', () {
    final repo = fresh();
    final thisMonth = rangeForPreset(PeriodPreset.thisMonth, DateTime.now());

    test('breakdowns add up to the total', () async {
      final e = await repo.workerEarnings(workerId: 'u-jonas', period: thisMonth);
      int sum(Iterable<int> xs) => xs.fold(0, (a, b) => a + b);
      expect(sum(e.byProduct.map((r) => r.amountCents)), e.totalCents);
      expect(sum(e.byJob.map((r) => r.amountCents)), e.totalCents);
      expect(sum(e.byDay.map((d) => d.amountCents)), e.totalCents);
    });

    test('filtering by job keeps only that job', () async {
      final e = await repo.workerEarnings(workerId: 'u-jonas', period: thisMonth, jobId: 'j-hotel');
      expect(e.byJob.map((r) => r.id), everyElement('j-hotel'));
    });
  });

  group('admin: dashboard and jobs', () {
    final repo = fresh();
    final thisWeek = rangeForPreset(PeriodPreset.thisWeek, DateTime.now());

    test('the demo story: Restaurant at risk, Tomas slowed down', () async {
      final d = await repo.adminDashboard(period: thisWeek);
      expect(d.openJobs, 4);
      expect(d.jobsAtRisk, 1);
      expect(d.orderStatus.firstWhere((j) => j.jobId == 'j-restaurant').forecastStatus, ForecastStatus.atRisk);
      expect(d.orderStatus.firstWhere((j) => j.jobId == 'j-hotel').forecastStatus, ForecastStatus.onTrack);
      final slowed = d.alerts.where((a) => a.kind == AlertKind.paceDrop).map((a) => a.workerId);
      expect(slowed, ['u-tomas']);
    });

    test('filtering by job keeps the same sections, with that job only', () async {
      final d = await repo.adminDashboard(period: thisWeek, jobId: 'j-hotel');
      expect(d.openJobs, 1);
      expect(d.orderStatus.single.jobId, 'j-hotel');
      expect(d.workers.map((w) => w.id).toSet(), {'u-jonas', 'u-rasa'});
    });

    test('job detail has a forecast and a day-by-day series', () async {
      final job = await repo.adminJobDetail(jobId: 'j-hotel');
      expect(job!.series.length, 21); // 20 days ago .. today
      expect(job.forecast.expectedFinish, isNotNull);
      expect(job.workers.length, 2);
    });

    test('over-target units show up on the job card', () async {
      final repo = fresh();
      // Café Uniforms: 220 aprons planned; log far more than what's left.
      await repo.logUnits(jobId: 'j-cafe', productId: 'p-apron', workerId: 'u-rasa', quantity: 400);
      final cafe = (await repo.adminJobs()).open.firstWhere((j) => j.jobId == 'j-cafe');
      expect(cafe.overTarget, greaterThan(0));
    });

    test('create, edit and close a job', () async {
      final repo = fresh();
      const items = [JobItem(productId: 'p-apron', target: 50)];
      final today = DateTime.now();
      final draft = JobDraft(
        name: 'Test order',
        startDate: today,
        deadline: today.add(const Duration(days: 10)),
        items: items,
        workerIds: const ['u-jonas'],
      );
      expect(
        repo.createJob(JobDraft(name: 'x', startDate: today, deadline: today, items: items, workerIds: const [])),
        throwsRule(RuleViolation.noWorkers),
      );
      final id = await repo.createJob(draft);
      expect((await repo.adminJobs()).open.any((j) => j.jobId == id), isTrue);

      await repo.setJobOpen(id, open: false);
      expect(
        repo.logUnits(jobId: id, productId: 'p-apron', workerId: 'u-jonas', quantity: 1),
        throwsRule(RuleViolation.jobClosed),
      );
    });

    test('editing an existing job protects what was produced', () async {
      final repo = fresh();
      final form = await repo.jobFormData(jobId: 'j-hotel');
      final existing = form.existing!;
      JobDraft withItems(List<JobItem> items) => JobDraft(
            name: existing.name,
            startDate: existing.startDate,
            deadline: existing.deadline,
            items: items,
            workerIds: existing.workerIds,
          );
      expect(
        repo.updateJob('j-hotel', withItems(const [JobItem(productId: 'p-napkin', target: 1), JobItem(productId: 'p-pillowcase', target: 500)])),
        throwsRule(RuleViolation.targetBelowProduced),
      );
      expect(
        repo.updateJob('j-hotel', withItems(const [JobItem(productId: 'p-napkin', target: 5000)])),
        throwsRule(RuleViolation.productInUse),
      );
      await repo.updateJob('j-hotel', withItems(const [JobItem(productId: 'p-napkin', target: 3000), JobItem(productId: 'p-pillowcase', target: 600)]));
      final job = await repo.adminJobDetail(jobId: 'j-hotel');
      expect(job!.products.firstWhere((p) => p.productId == 'p-napkin').target, 3000);
    });

    test('admin corrections: change once, or remove', () async {
      final repo = fresh();
      final entry = await repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 50);
      final before = (await repo.adminJobDetail(jobId: 'j-hotel'))!.totalPayoutCents;
      await repo.correctEntry(entryId: entry.id, newQuantity: 40);
      expect((await repo.adminJobDetail(jobId: 'j-hotel'))!.totalPayoutCents, before - 10 * 12);
      expect(repo.correctEntry(entryId: entry.id, newQuantity: 30), throwsRule(RuleViolation.alreadyCorrected));
    });
  });

  group('admin: products and people', () {
    test('rate change: new entries get the new rate, history grows', () async {
      final repo = fresh();
      expect(repo.createProduct(name: 'napkin', rateCents: 10), throwsRule(RuleViolation.nameTaken));
      await repo.updateProduct('p-napkin', name: 'Napkin', rateCents: 15);
      final entry = await repo.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 10);
      expect(entry.rateCents, 15);
      final detail = await repo.productDetail('p-napkin');
      expect(detail!.rateHistory.first.rateCents, 15);
      expect(detail.rateHistory.length, 2);
    });

    test('create a person, sign in, deactivate', () async {
      final repo = fresh();
      expect(
        repo.createPerson(const PersonDraft(fullName: 'X', username: 'jonas', phone: '', role: Role.worker, pin: '111111')),
        throwsRule(RuleViolation.usernameTaken),
      );
      final id = await repo.createPerson(
        const PersonDraft(fullName: 'Ieva Naujoji', username: 'ieva', phone: '', role: Role.worker, pin: '654321'),
      );
      expect(await repo.signIn('ieva', '654321'), isNotNull);
      await repo.setPersonActive(id, active: false, actingAdminId: 'u-admin');
      expect(await repo.signIn('ieva', '654321'), isNull);
    });

    test('an admin cannot deactivate themselves or change their own role', () async {
      final repo = fresh();
      expect(
        repo.setPersonActive('u-admin', active: false, actingAdminId: 'u-admin'),
        throwsRule(RuleViolation.cannotChangeSelf),
      );
      expect(
        repo.updatePerson(
          'u-admin',
          const PersonDraft(fullName: 'Ona Stankevičienė', username: 'admin', phone: '', role: Role.worker),
          actingAdminId: 'u-admin',
        ),
        throwsRule(RuleViolation.cannotChangeSelf),
      );
    });
  });
}
