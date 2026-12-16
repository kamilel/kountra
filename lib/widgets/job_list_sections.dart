import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/job_card.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/search_field.dart';

/// Remembers which sections of a list are expanded, so the choice survives
/// typing in the search box and coming back from a detail screen.
class SectionState {
  final _expanded = <String, bool>{};

  bool isExpanded(String id, {required bool byDefault}) => _expanded[id] ?? byDefault;

  void set(String id, bool expanded) => _expanded[id] = expanded;
}

/// The two sections of a job list (open + closed), or - while a search is
/// typed - the matching jobs from both. Shared by the worker and admin Jobs tabs.
List<Widget> jobListSections({
  required JobsData data,
  required String query,
  required String openTitle,
  required String closedTitle,
  required SectionState sections,
  required AppStrings strings,
  required ValueChanged<JobCardData> onOpen,
}) {
  List<Widget> cards(List<JobCardData> jobs, String emptyText) => jobs.isEmpty
      ? [
          Padding(
            padding: const EdgeInsets.only(bottom: kGap),
            child: Text(emptyText, style: AppText.small),
          ),
        ]
      : [for (final job in jobs) JobCard(job: job, onTap: () => onOpen(job))];

  if (query.trim().isNotEmpty) {
    return cards(data.all.where((j) => matchesQuery(j.name, query)).toList(), strings.noMatches);
  }
  return [
    CollapsibleCard(
      key: const ValueKey('open'),
      plain: true,
      title: openTitle,
      count: data.open.length,
      expanded: sections.isExpanded('open', byDefault: true),
      onChanged: (v) => sections.set('open', v),
      children: cards(data.open, strings.noJobs),
    ),
    CollapsibleCard(
      key: const ValueKey('closed'),
      plain: true,
      title: closedTitle,
      count: data.closed.length,
      expanded: sections.isExpanded('closed', byDefault: false),
      onChanged: (v) => sections.set('closed', v),
      children: cards(data.closed, strings.noJobs),
    ),
  ];
}
