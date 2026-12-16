import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/widgets/earnings_panel.dart';
import 'package:production_tracker/widgets/page.dart';

/// Worker Earnings tab: the shared earnings panel for the signed-in worker.
class WorkerEarningsScreen extends StatelessWidget {
  const WorkerEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).session.currentUser;
    if (user == null) return const SizedBox.shrink(); // signing out
    return TabPage(children: [EarningsPanel(workerId: user.id)]);
  }
}
