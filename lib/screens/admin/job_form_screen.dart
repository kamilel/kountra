import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/pill_chips.dart';
import 'package:production_tracker/widgets/date_field.dart';
import 'package:production_tracker/widgets/search_picker.dart';
import 'package:production_tracker/widgets/caption.dart';

/// Create a job (no [jobId]) or edit one.
///
/// When editing: targets can go up, or down but not below what's produced;
/// products that already have entries can't be removed; rates are global
/// (set on the product), so they are not part of this form.
class JobFormScreen extends StatefulWidget {
  const JobFormScreen({super.key, this.jobId});

  final String? jobId;

  bool get isEdit => jobId != null;

  @override
  State<JobFormScreen> createState() => _JobFormScreenState();
}

class _ItemRow {
  _ItemRow(this.productId, int? target) : target = TextEditingController(text: target?.toString() ?? '');

  String? productId; // null until chosen - no guessed default

  /// Not touched at all: skipped on save instead of being an error.
  bool get isBlank => productId == null && target.text.trim().isEmpty;
  final TextEditingController target;
}

class _JobFormScreenState extends State<JobFormScreen> {
  late final AppServices _services;
  late final AsyncController<JobFormData> _controller;

  final _name = TextEditingController();
  DateTime? _start; // empty until chosen (no guessed defaults)
  DateTime? _deadline;
  final _items = <_ItemRow>[];
  Set<String> _workerIds = {};
  bool _initialised = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    // No refreshOn: the form must not reload under the user while they type.
    _controller = AsyncController(fetch: () => _services.repository.jobFormData(jobId: widget.jobId));
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    for (final item in _items) {
      item.target.dispose();
    }
    super.dispose();
  }

  /// Fills the form once, when the data first arrives.
  void _initFrom(JobFormData data) {
    if (_initialised) return;
    _initialised = true;
    final existing = data.existing;
    if (existing != null) {
      _name.text = existing.name;
      _start = existing.startDate;
      _deadline = existing.deadline;
      _items.addAll(existing.items.map((i) => _ItemRow(i.productId, i.target)));
      _workerIds = existing.workerIds.toSet();
    } else {
      _items.add(_ItemRow(null, null)); // one empty row to start with
    }
  }

  void _addItem() {
    setState(() => _items.add(_ItemRow(null, null))); // empty row: pick the product yourself
  }

  void _removeItem(_ItemRow item) {
    setState(() => _items.remove(item));
    item.target.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    final s = AppStrings.of(context);
    final router = GoRouter.of(context);
    final tab = Routes.tabRoot(GoRouterState.of(context).matchedLocation);
    final messenger = ScaffoldMessenger.of(context);
    if (_start == null || _deadline == null) {
      setState(() => _error = s.violation(RuleViolation.datesRequired));
      return;
    }
    final rows = _items.where((i) => !i.isBlank).toList();
    if (rows.any((i) => i.productId == null)) {
      setState(() => _error = s.violation(RuleViolation.productRequired));
      return;
    }
    final draft = JobDraft(
      name: _name.text,
      startDate: _start!,
      deadline: _deadline!,
      items: [
        for (final item in rows) JobItem(productId: item.productId!, target: int.tryParse(item.target.text.trim()) ?? 0),
      ],
      workerIds: _workerIds.toList(),
    );

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.isEdit) {
        await _services.repository.updateJob(widget.jobId!, draft);
        router.pop();
      } else {
        final id = await _services.repository.createJob(draft);
        router.pushReplacement(Routes.job(tab, id)); // the form is replaced by the new job
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.saved), duration: const Duration(seconds: 3)));
    } on RuleException catch (e) {
      if (mounted) setState(() => _error = s.violation(e.violation));
    } catch (_) {
      if (mounted) setState(() => _error = s.violation(RuleViolation.unknown));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DetailPage(
      body: AsyncView<JobFormData>(
        controller: _controller,
        builder: (context, data) {
          _initFrom(data);
          return _form(context, data, s);
        },
      ),
    );
  }

  Widget _form(BuildContext context, JobFormData data, AppStrings s) {
    final muted = AppText.small;
    final far = DateTime(2100);
    final early = DateTime(2020);
    final used = _items.map((i) => i.productId).whereType<String>().toSet();
    // One empty row at a time, and only while unused products remain.
    final canAdd = _items.every((i) => i.productId != null) && data.products.any((p) => !p.archived && !used.contains(p.id));

    return DetailScroll(
      children: [
        Text(widget.isEdit ? s.editJob : s.newJob, style: AppText.headline.copyWith(fontSize: 24)),
        gap,
        TextField(
          controller: _name,
          maxLength: maxNameLength,
          textInputAction: TextInputAction.next,
          decoration: AppTheme.input(label: s.name, icon: Icons.work_outline),
        ),
        const SizedBox(height: 8),
        DateField(
          label: s.startDate,
          value: _start,
          firstDate: early,
          lastDate: far,
          onChanged: (d) => setState(() => _start = d),
        ),
        const SizedBox(height: 14),
        DateField(
          label: s.deadline,
          value: _deadline,
          firstDate: early,
          lastDate: far,
          onChanged: (d) => setState(() => _deadline = d),
        ),
        const SizedBox(height: 20),
        Caption(s.productsAndTargets),
        gapSmall,
        for (final item in _items) _itemCard(item, data, used, s, muted),
        OutlinedButton.icon(
          onPressed: canAdd ? _addItem : null,
          icon: const Icon(Icons.add),
          label: Text(s.addProduct),
        ),
        const SizedBox(height: 20),
        Caption(s.assignedWorkers),
        gapSmall,
        MultiPillChips<String>(
          options: [for (final w in data.workers) (w.id, w.fullName)],
          selected: _workerIds,
          onChanged: (ids) => setState(() => _workerIds = ids),
        ),
        const SizedBox(height: 24),
        if (_error != null) ...[
          Text(_error!, style: AppText.body.copyWith(color: AppColors.danger)),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                )
              : Text(widget.isEdit ? s.saveChanges : s.createJob),
        ),
      ],
    );
  }

  Widget _itemCard(_ItemRow item, JobFormData data, Set<String> used, AppStrings s, TextStyle? muted) {
    final produced = item.productId == null ? 0 : data.producedByProduct[item.productId] ?? 0;
    final locked = produced > 0; // has entries: product can't change or be removed
    // Each picker offers its own product plus products not used elsewhere.
    final options = [
      for (final p in data.products)
        if (p.id == item.productId || (!p.archived && !used.contains(p.id)))
          PickerOption(value: p.id, title: p.name, subtitle: s.perUnit(p.rateCents)),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Searchable list instead of a dropdown: there can be many products.
            // Locked (already has entries) = shown, but can't be changed.
            PickerField<String>(
              label: s.product,
              value: item.productId,
              options: options,
              enabled: !locked,
              sheetTitle: s.product,
              searchHint: s.searchProducts,
              onChanged: (id) => setState(() => item.productId = id),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: item.target,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    // The unit word stays visible after typing, so "300" is clear
                    // even though the label disappears.
                    decoration: AppTheme.input(label: s.targetQuantity).copyWith(suffixText: s.unitsSuffix),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: s.remove,
                  onPressed: locked || _items.length <= 1 ? null : () => _removeItem(item),
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.danger,
                ),
              ],
            ),
            if (locked) ...[
              const SizedBox(height: 6),
              Text(s.producedSoFar(produced), style: muted),
            ],
          ],
        ),
      ),
    );
  }
}
