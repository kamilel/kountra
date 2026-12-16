import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'package:production_tracker/app.dart';
import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/config/supabase_config.dart';
import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/data/offline/local_store.dart';
import 'package:production_tracker/data/offline/upload_queue.dart';
import 'package:production_tracker/data/payroll_export.dart';
import 'package:production_tracker/data/repository.dart';
import 'package:production_tracker/data/supabase/supabase_payroll_export.dart';
import 'package:production_tracker/data/supabase/supabase_repository.dart';
import 'package:production_tracker/l10n/locale_controller.dart';
import 'package:production_tracker/state/session.dart';

/// Run with the built-in demo data instead of the database (no internet
/// needed, nothing is saved):  flutter run --dart-define=MOCK=true
const useDemoData = bool.fromEnvironment('MOCK');

/// Entry point.
///
/// This is the only place that decides WHERE data comes from:
/// the Supabase database, or [DemoRepository] (made-up data in memory).
/// Screens only know the Repository interface, so they stay the same.
Future<void> main() async {
  // Portrait only: workers log units holding the phone upright, and the
  // screens are designed for a tall, narrow layout. (Must run before any
  // platform call, hence ensureInitialized.)
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final Repository repository;
  final PayrollExport payroll;
  UploadQueue? uploads;
  if (useDemoData) {
    final demo = DemoRepository();
    repository = demo;
    payroll = EnginePayrollExport(demo);
  } else {
    await Supabase.initialize(url: SupabaseConfig.url, publishableKey: SupabaseConfig.anonKey);
    // Offline logging: the upload queue and the saved copy live in files on the phone.
    final supabase = SupabaseRepository(Supabase.instance.client, store: await FileStore.open());
    repository = supabase;
    uploads = supabase.uploads;
    payroll = SupabasePayrollExport(Supabase.instance.client);
  }

  final session = Session(repository);
  await session.restore(); // still signed in from last time? Skip the login screen.

  final services = AppServices(
    repository: repository,
    session: session,
    locale: LocaleController(),
    payroll: payroll,
    uploads: uploads,
  );

  runApp(AppScope(services: services, child: const ProductionApp()));
}
