import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/product.dart';

/// The data the [CalculationEngine] works on: people, products, rates, jobs
/// and the production log.
///
/// Where it comes from:
/// - SupabaseRepository: downloaded from the database after sign-in;
/// - DemoRepository: made up by buildDemoData() (tests, offline demo).
class EngineData {
  EngineData({
    required this.people,
    required this.products,
    required this.rateHistory,
    required this.jobs,
    required this.entries,
    Map<String, String>? pins,
    Map<String, Map<String, int>>? teamUnits,
    this.payrollClosedThrough,
  })  : pins = pins ?? {},
        teamUnits = teamUnits ?? {};

  // All lists and maps are changeable: the engine edits them when something
  // is saved (in the Supabase version, until the fresh download replaces them).
  final List<Person> people;
  final List<Product> products;
  final Map<String, List<RateChange>> rateHistory; // oldest first
  final List<Job> jobs;
  final List<LogEntry> entries;

  /// personId -> PIN. Demo only, never like this for real: with Supabase it
  /// stays empty, because logins are checked by Supabase Auth.
  final Map<String, String> pins;

  /// Colleagues' work on a WORKER's phone: job -> product -> units made by
  /// the other workers. A worker may not read colleagues' entries (privacy),
  /// so the database sends only these totals (team_production()). Job
  /// progress adds them to the worker's own entries. Empty for admins (they
  /// have every entry) and in the demo.
  final Map<String, Map<String, int>> teamUnits;

  /// Last day of the last closed payroll month. Changeable (admin closes months).
  DateTime? payrollClosedThrough;
}
