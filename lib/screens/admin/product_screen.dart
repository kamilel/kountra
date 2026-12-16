import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/dialogs.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/label_value_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/search_picker.dart';
import 'package:production_tracker/widgets/switch_title.dart';
import 'package:production_tracker/widgets/progress_bar.dart';
import 'package:production_tracker/widgets/status_pill.dart';

/// Admin product screen: current rate, totals, rate history (the rate
/// snapshot idea), the jobs that use it, and Edit / Archive.
class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.productId});

  final String productId;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  late final AppServices _services;
  late final AsyncController<ProductDetail?> _controller;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _controller = AsyncController(
      fetch: () => _services.repository.productDetail(widget.productId),
      refreshOn: _services.repository,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleArchived(ProductDetail detail) async {
    final s = AppStrings.of(context);
    final archiving = !detail.product.archived;
    if (archiving) {
      final ok = await confirmDialog(
        context,
        title: s.archive,
        message: s.archiveConfirm,
        confirmLabel: s.archive,
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    String message = s.saved;
    try {
      await _services.repository.setProductArchived(detail.product.id, archived: archiving);
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message);
  }

  Future<void> _switchProduct() async {
    final s = AppStrings.of(context);
    final rows = await _services.repository.adminProducts();
    if (!mounted) return;
    final picked = await showSearchPicker<String>(
      context,
      title: s.switchProduct,
      searchHint: s.searchProducts,
      selected: widget.productId,
      options: [
        for (final r in rows)
          PickerOption(
            value: r.product.id,
            title: r.product.name,
            subtitle: [s.perUnit(r.product.rateCents), if (r.product.archived) s.archivedLabel].join(' · '),
          ),
      ],
    );
    if (!mounted) return;
    if (picked != null && picked != widget.productId) context.switchToProduct(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      actions: [
        RoundIconButton(
          icon: Icons.edit_outlined,
          tooltip: s.editProduct,
          onPressed: () => context.openEdit(),
        ),
      ],
      body: AsyncView<ProductDetail?>(
        controller: _controller,
        builder: (context, detail) => detail == null ? Center(child: Text(s.notFound)) : _content(context, detail, s),
      ),
    );
  }

  Widget _content(BuildContext context, ProductDetail detail, AppStrings s) {
    final product = detail.product;
    return DetailScroll(
      children: [
        SwitchTitle(title: product.name, hint: s.switchProduct, onTap: _switchProduct),
        if (product.archived) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TagPill(
              icon: Icons.archive_outlined,
              label: s.archivedLabel,
              color: AppColors.dark,
              background: AppColors.neutralSoft,
            ),
          ),
        ],
        gap,
        AppCard(
          gradient: true,
          child: LabelledNumber(label: s.currentRate, value: s.perUnit(product.rateCents), big: true),
        ),
        gap,
        AppCard(
          child: SplitNumbers(
            left: LabelledNumber(label: s.unitsThisMonth, value: s.number(detail.unitsThisMonth)),
            right: LabelledNumber(label: s.paidThisMonth, value: s.money(detail.paidThisMonthCents)),
          ),
        ),
        gap,
        AppCard(
          child: SplitNumbers(
            left: LabelledNumber(label: s.unitsAllTime, value: s.number(detail.unitsAllTime)),
            right: LabelledNumber(label: s.paidAllTime, value: s.money(detail.paidAllTimeCents)),
          ),
        ),
        gap,
        // ---- rate history as a small timeline ----
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.rateHistory),
              const SizedBox(height: 12),
              for (var i = 0; i < detail.rateHistory.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: i == 0 ? AppColors.accent : AppColors.line,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: LabelValueRow(
                          label: s.since(detail.rateHistory[i].from),
                          value: s.perUnit(detail.rateHistory[i].rateCents),
                          valueStyle: AppText.body.copyWith(fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(s.rateChangeNote, style: AppText.small),
            ],
          ),
        ),
        gap,
        CollapsibleCard(
          title: s.jobsWithProduct,
          count: detail.jobs.length,
          expanded: true,
          children: [
            if (detail.jobs.isEmpty) Text(s.noJobs, style: AppText.small),
            for (final job in detail.jobs)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.openJob(job.jobId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(job.jobName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      ProgressBar(
                        value: job.target <= 0 ? 0 : job.produced / job.target,
                        color: job.status == JobStatus.open ? AppColors.accent : AppColors.muted,
                      ),
                      const SizedBox(height: 4),
                      LabelValueRow(
                        label: job.status == JobStatus.open ? s.openSection : s.closedSection,
                        value: s.producedOfTarget(job.produced, job.target),
                        valueStyle: AppText.small.copyWith(color: AppColors.dark, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        gap,
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _toggleArchived(detail),
          icon: Icon(product.archived ? Icons.unarchive_outlined : Icons.archive_outlined),
          label: Text(product.archived ? s.unarchive : s.archive),
        ),
      ],
    );
  }
}
