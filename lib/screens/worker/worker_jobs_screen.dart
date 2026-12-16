import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/job_list_sections.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/search_field.dart';

/// Worker Jobs tab: search on top; current jobs (open) and previous jobs
/// (collapsed) below. While typing, matching jobs from both lists are shown.
class WorkerJobsScreen extends StatefulWidget {
  const WorkerJobsScreen({super.key});

  @override
  State<WorkerJobsScreen> createState() => _WorkerJobsScreenState();
}

class _WorkerJobsScreenState extends State<WorkerJobsScreen> {
  late final AsyncController<JobsData> _controller;
  final _search = TextEditingController();
  final _sections = SectionState(); // remembers which sections are collapsed

  @override
  void initState() {
    super.initState();
    final services = AppScope.of(context);
    final userId = services.session.currentUser!.id;
    _controller = AsyncController(
      fetch: () => services.repository.workerJobs(userId),
      refreshOn: services.repository,
    );
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return TabPage(
      // Pull-to-refresh downloads the latest data; this screen then redraws by itself.
      onRefresh: AppScope.of(context).repository.refresh,
      children: [
        SearchField(controller: _search, hint: s.searchJobs),
        gap,
        AsyncView<JobsData>(
          controller: _controller,
          builder: (context, data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: jobListSections(
              data: data,
              query: _search.text,
              openTitle: s.currentJobs,
              closedTitle: s.previousJobs,
              sections: _sections,
              strings: s,
              onOpen: (job) => context.openJob(job.jobId),
            ),
          ),
        ),
      ],
    );
  }
}
