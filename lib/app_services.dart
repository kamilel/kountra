import 'package:flutter/widgets.dart';

import 'package:production_tracker/data/offline/upload_queue.dart';
import 'package:production_tracker/data/payroll_export.dart';
import 'package:production_tracker/data/repository.dart';
import 'package:production_tracker/l10n/locale_controller.dart';
import 'package:production_tracker/state/session.dart';

/// The app-wide objects every screen may need, bundled together.
class AppServices {
  const AppServices({
    required this.repository,
    required this.session,
    required this.locale,
    this.payroll,
    this.uploads,
  });

  /// Where all data comes from (Supabase, or the demo data).
  final Repository repository;

  /// Who is signed in.
  final Session session;

  /// Which language the app is shown in.
  final LocaleController locale;

  /// The payroll export (admins). Null = the Export button is hidden
  /// (e.g. in tests that don't need it).
  final PayrollExport? payroll;

  /// Entries saved on the phone, waiting to be uploaded (Supabase only).
  /// Null = no offline queue (the demo data is never uploaded anywhere).
  final UploadQueue? uploads;
}

/// Makes [AppServices] reachable from any screen with `AppScope.of(context)`.
///
/// The services never change while the app runs, so screens only read them;
/// they listen to the individual objects (session, locale, repository) instead.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AppScope>();
    assert(element != null, 'AppScope is missing above this widget.');
    return (element!.widget as AppScope).services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}
