import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/job_list_sections.dart';
import 'package:production_tracker/widgets/list_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/pill_chips.dart';
import 'package:production_tracker/widgets/search_field.dart';

enum _View { jobs, products }

/// Admin Jobs tab: Jobs | Products pills with a blue "+" button, search,
/// and Open/Closed (or Active/Archived) sections.
class AdminJobsScreen extends StatefulWidget {
  const AdminJobsScreen({super.key});

  @override
  State<AdminJobsScreen> createState() => _AdminJobsScreenState();
}

class _AdminJobsScreenState extends State<AdminJobsScreen> {
  late final AsyncController<JobsData> _jobs;
  late final AsyncController<List<ProductRow>> _products;
  final _search = TextEditingController();
  final _jobSections = SectionState();
  final _productSections = SectionState();
  _View _view = _View.jobs;

  @override
  void initState() {
    super.initState();
    final repository = AppScope.of(context).repository;
    _jobs = AsyncController(fetch: repository.adminJobs, refreshOn: repository);
    _products = AsyncController(fetch: repository.adminProducts, refreshOn: repository);
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _jobs.dispose();
    _products.dispose();
    _search.dispose();
    super.dispose();
  }

  void _switchView(_View view) {
    if (view == _view) return;
    _search.clear(); // a search for jobs makes no sense for products
    setState(() => _view = view);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isJobs = _view == _View.jobs;
    return TabPage(
      children: [
        Row(
          children: [
            Expanded(
              child: PillChips<_View>(
                options: [(_View.jobs, s.tabJobs), (_View.products, s.products)],
                selected: _view,
                onSelected: _switchView,
              ),
            ),
            const SizedBox(width: 8),
            RoundIconButton(
              icon: Icons.add,
              filled: true,
              tooltip: isJobs ? s.newJob : s.newProduct,
              onPressed: () => context.push(isJobs ? Routes.newJob : Routes.newProduct),
            ),
          ],
        ),
        gap,
        SearchField(controller: _search, hint: isJobs ? s.searchJobs : s.searchProducts),
        gap,
        if (isJobs)
          AsyncView<JobsData>(
            controller: _jobs,
            builder: (context, data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: jobListSections(
                data: data,
                query: _search.text,
                openTitle: s.openSection,
                closedTitle: s.closedSection,
                sections: _jobSections,
                strings: s,
                onOpen: (job) => context.openJob(job.jobId),
              ),
            ),
          )
        else
          AsyncView<List<ProductRow>>(
            controller: _products,
            builder: (context, rows) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _productSectionsFor(context, rows, s),
            ),
          ),
      ],
    );
  }

  List<Widget> _productSectionsFor(BuildContext context, List<ProductRow> rows, AppStrings s) {
    Widget card(List<ProductRow> list, String emptyText) => AppCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: list.isEmpty
              ? Padding(padding: const EdgeInsets.all(4), child: Text(emptyText, style: AppText.small))
              : Column(
                  children: [
                    for (final row in list)
                      ListRow(
                        icon: Icons.inventory_2_outlined,
                        badgeColor: row.product.archived ? AppColors.neutralSoft : AppColors.accentSoft,
                        title: row.product.name,
                        subtitle: '${s.perUnit(row.product.rateCents)} · ${s.openJobCount(row.openJobCount)}',
                        onTap: () => context.openProduct(row.product.id),
                      ),
                  ],
                ),
        );

    if (_search.text.trim().isNotEmpty) {
      return [card(rows.where((r) => matchesQuery(r.product.name, _search.text)).toList(), s.noMatches)];
    }
    final active = rows.where((r) => !r.product.archived).toList();
    final archived = rows.where((r) => r.product.archived).toList();
    return [
      CollapsibleCard(
        key: const ValueKey('active'),
        plain: true,
        title: s.activeSection,
        count: active.length,
        expanded: _productSections.isExpanded('active', byDefault: true),
        onChanged: (v) => _productSections.set('active', v),
        children: [card(active, s.noProducts)],
      ),
      CollapsibleCard(
        key: const ValueKey('archived'),
        plain: true,
        title: s.archivedSection,
        count: archived.length,
        expanded: _productSections.isExpanded('archived', byDefault: false),
        onChanged: (v) => _productSections.set('archived', v),
        children: [card(archived, s.noProducts)],
      ),
    ];
  }
}
