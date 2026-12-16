import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/data/demo/demo_repository.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/locale_controller.dart';
import 'package:production_tracker/screens/admin/admin_home_screen.dart';
import 'package:production_tracker/screens/admin/admin_job_screen.dart';
import 'package:production_tracker/screens/admin/admin_jobs_screen.dart';
import 'package:production_tracker/screens/admin/admin_workers_screen.dart';
import 'package:production_tracker/screens/admin/job_form_screen.dart';
import 'package:production_tracker/screens/admin/person_form_screen.dart';
import 'package:production_tracker/screens/admin/product_form_screen.dart';
import 'package:production_tracker/screens/admin/product_screen.dart';
import 'package:production_tracker/screens/admin/worker_admin_screen.dart';
import 'package:production_tracker/screens/common/profile_screen.dart';
import 'package:production_tracker/screens/worker/worker_earnings_screen.dart';
import 'package:production_tracker/screens/worker/worker_home_screen.dart';
import 'package:production_tracker/screens/worker/worker_job_screen.dart';
import 'package:production_tracker/screens/worker/worker_jobs_screen.dart';
import 'package:production_tracker/state/session.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// Layout stress test: every screen in the worst realistic conditions
/// - the narrowest common phone (320 wide), Lithuanian (longer words) and
/// English, and 150% text size (phone accessibility setting).
///
/// If any text or row doesn't fit, Flutter reports an "overflow" error and
/// the test fails - so layout problems are caught without checking by hand.
/// The screen is made very tall so every part of each list is laid out.
Future<void> pumpStressed(
  WidgetTester tester,
  Widget screen, {
  required String language,
  String username = 'jonas',
}) async {
  tester.view.physicalSize = const Size(320, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final repository = DemoRepository(latency: Duration.zero);
  final services = AppServices(
    repository: repository,
    session: Session(repository),
    locale: LocaleController()..setLocale(Locale(language)),
  );
  await tester.runAsync(() => services.session.signIn(username, '123456'));

  await tester.pumpWidget(
    AppScope(
      services: services,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(language),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final language in ['lt', 'en']) {
    group('worker screens fit at 320 wide, 150% text, $language', () {
      final screens = <String, Widget>{
        'Home': const WorkerHomeScreen(),
        'Jobs': const WorkerJobsScreen(),
        'Job with very long names': const WorkerJobScreen(jobId: 'j-banquet'),
        'Job with product chips': const WorkerJobScreen(jobId: 'j-hotel'),
        'Closed job': const WorkerJobScreen(jobId: 'j-guesthouse'),
        'Earnings': const WorkerEarningsScreen(),
        'Profile': const ProfileScreen(),
      };
      screens.forEach((name, screen) {
        testWidgets(name, (tester) async {
          await pumpStressed(tester, screen, language: language);
          expect(find.byWidget(screen), findsOneWidget);
        });
      });
    });

    group('admin screens fit at 320 wide, 150% text, $language', () {
      final screens = <String, Widget>{
        'Home (dashboard)': const AdminHomeScreen(),
        'Jobs list': const AdminJobsScreen(),
        'Job at risk': const AdminJobScreen(jobId: 'j-restaurant'),
        'Job with very long names': const AdminJobScreen(jobId: 'j-banquet'),
        'Closed job': const AdminJobScreen(jobId: 'j-guesthouse'),
        'New job form': const JobFormScreen(),
        'Edit job form': const JobFormScreen(jobId: 'j-banquet'),
        'Product with long name': const ProductScreen(productId: 'p-banquet-napkin'),
        'Product with rate history': const ProductScreen(productId: 'p-pillowcase'),
        'Edit product form': const ProductFormScreen(productId: 'p-banquet-napkin'),
        'Workers list': const AdminWorkersScreen(),
        'Worker with pace drop': const WorkerAdminScreen(personId: 'u-tomas'),
        'Edit worker form': const PersonFormScreen(personId: 'u-rasa'),
        'Profile': const ProfileScreen(),
      };
      screens.forEach((name, screen) {
        testWidgets(name, (tester) async {
          await pumpStressed(tester, screen, language: language, username: 'admin');
          expect(find.byWidget(screen), findsOneWidget);
        });
      });

      testWidgets('Products list', (tester) async {
        await pumpStressed(tester, const AdminJobsScreen(), language: language, username: 'admin');
        await tester.tap(find.text(language == 'lt' ? 'Gaminiai' : 'Products'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(language == 'lt' ? 'ARCHYVUOTI' : 'ARCHIVED')); // expand (captions are uppercase)
        await tester.pumpAndSettle();
        expect(find.byType(AdminJobsScreen), findsOneWidget);
      });
    });
  }
}
