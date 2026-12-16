import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:swipeable_page_route/swipeable_page_route.dart';

import 'package:production_tracker/models/person.dart';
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
import 'package:production_tracker/screens/login/login_screen.dart';
import 'package:production_tracker/screens/worker/worker_earnings_screen.dart';
import 'package:production_tracker/screens/worker/worker_home_screen.dart';
import 'package:production_tracker/screens/worker/worker_job_screen.dart';
import 'package:production_tracker/screens/worker/worker_jobs_screen.dart';
import 'package:production_tracker/state/session.dart';
import 'package:production_tracker/widgets/tab_shell.dart';

/// Every address in the app, in one place.
/// `/w/...` = worker area, `/a/...` = admin area.
///
/// How navigation works:
/// - Each tab has a root address (e.g. `/a/home`) and keeps its own history.
/// - Detail screens (job, product, worker) can be opened from ANY tab. They
///   are opened ON TOP of the current screen (`push`), inside the current
///   tab, so Back (and the iPhone edge swipe) always returns to the screen
///   you came from: job -> product -> Back = that job again.
/// - Their addresses are "tab root + kind + id": `/a/home/job/j-1`,
///   `/a/jobs/product/p-2`, `/w/jobs/job/j-1` ...
/// Screens use the [AppNav] helpers below instead of building addresses.
class Routes {
  static const login = '/login';

  // worker tabs
  static const workerHome = '/w/home';
  static const workerJobs = '/w/jobs';
  static const workerEarnings = '/w/earnings';
  static const workerProfile = '/w/profile';

  // admin tabs
  static const adminHome = '/a/home';
  static const adminJobs = '/a/jobs';
  static const adminWorkers = '/a/workers';
  static const adminProfile = '/a/profile';

  // detail screens, inside a tab ([tab] = a tab root above)
  static String job(String tab, String jobId) => '$tab/job/$jobId';
  static String product(String tab, String productId) => '$tab/product/$productId';
  static String worker(String tab, String personId) => '$tab/worker/$personId';
  static String edit(String detail) => '$detail/edit';

  // "new" forms
  static const newJob = '$adminJobs/job/new';
  static const newProduct = '$adminJobs/product/new';
  static const newWorker = '$adminWorkers/worker/new';

  /// The root of the tab a screen belongs to: `/a/jobs/job/j-1` -> `/a/jobs`.
  static String tabRoot(String location) {
    final parts = location.split('/'); // ['', 'a', 'jobs', 'job', 'j-1']
    return parts.length >= 3 ? '/${parts[1]}/${parts[2]}' : location;
  }
}

/// Navigation used by the screens: `context.openJob(id)` etc.
/// Always stays in the current tab and adds to its history.
extension AppNav on BuildContext {
  String get _tab => Routes.tabRoot(GoRouterState.of(this).matchedLocation);

  void openJob(String jobId) => push(Routes.job(_tab, jobId));
  void openProduct(String productId) => push(Routes.product(_tab, productId));
  void openWorker(String personId) => push(Routes.worker(_tab, personId));

  /// The edit form of the detail screen we're on.
  void openEdit() => push(Routes.edit(GoRouterState.of(this).matchedLocation));

  /// Jump to another item of the same kind (the ⇅ title): replaces the
  /// current screen, so Back still goes to where you came from.
  void switchToJob(String jobId) => pushReplacement(Routes.job(_tab, jobId));
  void switchToProduct(String productId) => pushReplacement(Routes.product(_tab, productId));
  void switchToWorker(String personId) => pushReplacement(Routes.worker(_tab, personId));
}

/// Detail screens (and their forms) slide in from the right and can be
/// swiped back from ANYWHERE on the screen, like iPhone apps - not only from
/// the thin left edge Flutter allows by default.
Page<void> _swipeable(GoRouterState state, Widget screen) =>
    SwipeablePage<void>(key: state.pageKey, builder: (_) => screen);

/// Detail screens the WORKER can open from a tab.
List<RouteBase> _workerDetails() => [
      GoRoute(
        path: 'job/:jobId',
        // The key makes a different job ID build a NEW screen
        // (otherwise Flutter could reuse the old one with old data).
        pageBuilder: (context, state) {
          final id = state.pathParameters['jobId']!;
          return _swipeable(state, WorkerJobScreen(key: ValueKey('job-$id'), jobId: id));
        },
      ),
    ];

/// Detail screens the ADMIN can open from any tab (each tab gets its own
/// copy, so they stay inside that tab). Fixed words ("new") come before ":id".
List<RouteBase> _adminDetails({bool withNewForms = false, bool withNewWorker = false}) => [
      if (withNewForms) ...[
        GoRoute(path: 'job/new', pageBuilder: (context, state) => _swipeable(state, const JobFormScreen())),
        GoRoute(path: 'product/new', pageBuilder: (context, state) => _swipeable(state, const ProductFormScreen())),
      ],
      if (withNewWorker) GoRoute(path: 'worker/new', pageBuilder: (context, state) => _swipeable(state, const PersonFormScreen())),
      GoRoute(
        path: 'job/:jobId',
        pageBuilder: (context, state) {
          final id = state.pathParameters['jobId']!;
          return _swipeable(state, AdminJobScreen(key: ValueKey('admin-job-$id'), jobId: id));
        },
        routes: [
          GoRoute(path: 'edit', pageBuilder: (context, state) => _swipeable(state, JobFormScreen(jobId: state.pathParameters['jobId']!))),
        ],
      ),
      GoRoute(
        path: 'product/:productId',
        pageBuilder: (context, state) {
          final id = state.pathParameters['productId']!;
          return _swipeable(state, ProductScreen(key: ValueKey('product-$id'), productId: id));
        },
        routes: [
          GoRoute(
            path: 'edit',
            pageBuilder: (context, state) => _swipeable(state, ProductFormScreen(productId: state.pathParameters['productId']!)),
          ),
        ],
      ),
      GoRoute(
        path: 'worker/:personId',
        pageBuilder: (context, state) {
          final id = state.pathParameters['personId']!;
          return _swipeable(state, WorkerAdminScreen(key: ValueKey('person-$id'), personId: id));
        },
        routes: [
          GoRoute(
            path: 'edit',
            pageBuilder: (context, state) => _swipeable(state, PersonFormScreen(personId: state.pathParameters['personId']!)),
          ),
        ],
      ),
    ];

GoRouter buildRouter(Session session) {
  return GoRouter(
    initialLocation: Routes.login,
    // Re-check the redirect rules whenever someone signs in or out.
    refreshListenable: session,
    redirect: (context, state) => appRedirect(session.currentUser?.role, state.matchedLocation),
    routes: [
      GoRoute(path: '/', redirect: (context, state) => Routes.login),
      GoRoute(path: Routes.login, builder: (context, state) => const LoginScreen()),

      // ----- Worker area: 4 tabs, each remembers its own screen stack -----
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => TabShell(navigationShell: navigationShell, tabs: workerTabs),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.workerHome,
              builder: (context, state) => const WorkerHomeScreen(),
              routes: _workerDetails(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.workerJobs,
              builder: (context, state) => const WorkerJobsScreen(),
              routes: _workerDetails(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.workerEarnings, builder: (context, state) => const WorkerEarningsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.workerProfile, builder: (context, state) => const ProfileScreen()),
          ]),
        ],
      ),

      // ----- Admin area: 4 tabs -----
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => TabShell(navigationShell: navigationShell, tabs: adminTabs),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.adminHome,
              builder: (context, state) => const AdminHomeScreen(),
              routes: _adminDetails(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.adminJobs,
              builder: (context, state) => const AdminJobsScreen(),
              routes: _adminDetails(withNewForms: true),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.adminWorkers,
              builder: (context, state) => const AdminWorkersScreen(),
              routes: _adminDetails(withNewWorker: true),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.adminProfile, builder: (context, state) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
  );
}

/// The access rules, as a plain function so it can be unit tested.
/// Returns where to send the user instead, or null to allow the location.
String? appRedirect(Role? role, String location) {
  final atLogin = location == Routes.login;

  // Not signed in: only the login screen is allowed.
  if (role == null) return atLogin ? null : Routes.login;

  final home = role == Role.worker ? Routes.workerHome : Routes.adminHome;

  // Signed in: skip the login screen.
  if (atLogin) return home;

  // Keep each role inside its own area.
  if (role == Role.worker && location.startsWith('/a/')) return home;
  if (role == Role.admin && location.startsWith('/w/')) return home;

  return null;
}
