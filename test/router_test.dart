import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/router.dart';

void main() {
  group('access rules', () {
    test('signed out: everything goes to login', () {
      expect(appRedirect(null, Routes.workerHome), Routes.login);
      expect(appRedirect(null, Routes.job(Routes.adminJobs, 'j-hotel')), Routes.login);
      expect(appRedirect(null, Routes.login), isNull);
    });

    test('signed in: login screen is skipped', () {
      expect(appRedirect(Role.worker, Routes.login), Routes.workerHome);
      expect(appRedirect(Role.admin, Routes.login), Routes.adminHome);
    });

    test('each role stays in its own area', () {
      expect(appRedirect(Role.worker, Routes.adminJobs), Routes.workerHome);
      expect(appRedirect(Role.worker, Routes.edit(Routes.worker(Routes.adminWorkers, 'u-jonas'))), Routes.workerHome);
      expect(appRedirect(Role.admin, Routes.workerJobs), Routes.adminHome);
      expect(appRedirect(Role.worker, Routes.job(Routes.workerJobs, 'j-hotel')), isNull);
      expect(appRedirect(Role.worker, Routes.job(Routes.workerHome, 'j-hotel')), isNull);
      expect(appRedirect(Role.admin, Routes.edit(Routes.product(Routes.adminHome, 'p-napkin'))), isNull);
    });
  });

  group('addresses', () {
    test('detail screens live inside the tab they were opened from', () {
      expect(Routes.job(Routes.workerHome, 'j1'), '/w/home/job/j1');
      expect(Routes.job(Routes.adminJobs, 'j1'), '/a/jobs/job/j1');
      expect(Routes.product(Routes.adminHome, 'p1'), '/a/home/product/p1');
      expect(Routes.edit(Routes.worker(Routes.adminWorkers, 'u1')), '/a/workers/worker/u1/edit');
    });

    test('tab root is found from any address inside the tab', () {
      expect(Routes.tabRoot('/a/jobs/job/j1/edit'), Routes.adminJobs);
      expect(Routes.tabRoot('/w/home/job/j1'), Routes.workerHome);
      expect(Routes.tabRoot(Routes.adminWorkers), Routes.adminWorkers);
    });
  });
}
