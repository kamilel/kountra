import 'package:production_tracker/data/demo/demo_data.dart';
import 'package:production_tracker/data/engine/calculation_engine.dart';

/// The app without a database: the calculation engine filled with made-up
/// data (the demo story), answering after a short delay like a real server.
/// Nothing is saved - it starts fresh every time.
///
/// Used by the tests, and by `flutter run --dart-define=MOCK=true`
/// (a backup for presentations without internet).
class DemoRepository extends CalculationEngine {
  DemoRepository({DateTime? now, super.latency = const Duration(milliseconds: 250)})
      : super(buildDemoData(now ?? DateTime.now()));
}
