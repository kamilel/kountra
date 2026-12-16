import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/data/demo/demo_data.dart';
import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/data/engine/calculation_engine.dart';
import 'package:production_tracker/data/engine/engine_data.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/models/log_entry.dart';

/// SupabaseRepository relies on two things tested here:
/// 1. the engine gives the same answers on data loaded from elsewhere;
/// 2. every write APPENDS its new entries to the end of the list, in order
///    (it sends exactly `entries.sublist(before)` to the server).
void main() {
  final now = DateTime.now();

  CalculationEngine loaded() {
    final demo = buildDemoData(now);
    return CalculationEngine(EngineData(
      people: [...demo.people],
      products: [...demo.products],
      rateHistory: {for (final e in demo.rateHistory.entries) e.key: [...e.value]},
      jobs: [...demo.jobs],
      entries: [...demo.entries],
      payrollClosedThrough: demo.payrollClosedThrough,
    ));
  }

  test('same answers as the demo repository', () async {
    final demo = DemoRepository(now: now, latency: Duration.zero);
    final engine = loaded();
    final period = rangeForPreset(PeriodPreset.thisMonth, now);
    final a = await demo.adminDashboard(period: period);
    final b = await engine.adminDashboard(period: period);
    expect(b.payoutCents, a.payoutCents);
    expect(b.unitsProduced, a.unitsProduced);
    expect((await engine.adminJobs()).open.length, (await demo.adminJobs()).open.length);
  });

  test("a worker's copy: own entries + colleagues' totals give the same job progress", () async {
    final demo = buildDemoData(now);
    // What Supabase sends Jonas: only his own entries ...
    final own = demo.entries.where((e) => e.workerId == 'u-jonas').toList();
    // ... plus colleagues' totals per job and product (team_production()).
    final team = <String, Map<String, int>>{};
    for (final e in demo.entries.where((e) => e.workerId != 'u-jonas')) {
      final perProduct = team.putIfAbsent(e.jobId, () => {});
      perProduct[e.productId] = (perProduct[e.productId] ?? 0) + e.quantity;
    }
    final jonasPhone = CalculationEngine(EngineData(
      people: [...demo.people],
      products: [...demo.products],
      rateHistory: demo.rateHistory,
      jobs: [...demo.jobs],
      entries: own,
      teamUnits: team,
      payrollClosedThrough: demo.payrollClosedThrough,
    ));
    final everything = DemoRepository(now: now, latency: Duration.zero);

    final a = await everything.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas');
    final b = await jonasPhone.workerJobDetail(jobId: 'j-hotel', workerId: 'u-jonas');
    expect(b!.progress, a!.progress);
    expect([for (final p in b.products) p.produced], [for (final p in a.products) p.produced]);
    expect([for (final p in b.products) p.mine], [for (final p in a.products) p.mine]);
    expect(b.entryCount, a.entryCount); // the list still shows only his own entries
  });

  test('loaded data has no PINs: real logins are checked by Supabase', () {
    expect(loaded().data.pins, isEmpty);
  });

  test('writes append their new entries at the end, in order', () async {
    final engine = loaded();
    List<LogEntry> added(int before) => engine.data.entries.sublist(before);

    var before = engine.data.entries.length;
    final entry = await engine.logUnits(jobId: 'j-hotel', productId: 'p-napkin', workerId: 'u-jonas', quantity: 12);
    expect(added(before).map((e) => e.id), [entry.id]);

    before = engine.data.entries.length;
    await engine.correctEntry(entryId: entry.id, newQuantity: 10);
    final correction = added(before);
    expect(correction.length, 2);
    expect(correction[0].reversesId, entry.id); // the reversal goes first...
    expect(correction[1].editedFromId, entry.id); // ...the server checks it exists
    expect(correction[1].quantity, 10);

    before = engine.data.entries.length;
    await engine.undoEntry(entryId: correction[1].id, workerId: 'u-jonas');
    expect(added(before).single.reversesId, correction[1].id);
  });
}
