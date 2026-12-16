import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/pill_chips.dart';
import 'package:production_tracker/widgets/search_picker.dart';

/// Choose a product, type a quantity, tap the blue Log button.
/// The day defaults to today; "Today ▾" opens a calendar to log for an
/// earlier day (from [earliestDay] up to today). Below the button,
/// "Fill from a week" opens the week-copy sheet ([onFill]).
///
/// Products appear as pills (one tap) when there are few with short names,
/// otherwise as a field that opens a searchable list, so long names and
/// many products still fit.
class LogUnitsForm extends StatefulWidget {
  const LogUnitsForm({
    super.key,
    required this.products,
    required this.onSubmit,
    required this.earliestDay,
    this.onFill,
    this.header,
    this.title,
    this.bare = false,
  });

  final List<ProductProgress> products;

  /// Saves the entry. Returns null on success, or the rule that was broken.
  final Future<RuleViolation?> Function(String productId, int quantity, DateTime workDate) onSubmit;

  /// The first day the calendar allows (job start / after closed payroll).
  final DateTime earliestDay;

  /// Opens "fill from a week"; no button when null.
  final VoidCallback? onFill;

  /// Optional extra field above the product (admin: which worker).
  final Widget? header;

  /// Caption of the card; default "Log completed units".
  final String? title;

  /// True: just the form, without its own card and caption - for use inside
  /// another card (the admin's collapsible "Log for a worker").
  final bool bare;

  @override
  State<LogUnitsForm> createState() => _LogUnitsFormState();
}

class _LogUnitsFormState extends State<LogUnitsForm> {
  static const _maxPills = 4;
  static const _maxPillNameLength = 24;

  final _quantity = TextEditingController();
  String? _productId;
  DateTime _day = dateOnly(DateTime.now());
  String? _error;
  bool _busy = false;

  bool get _useDropdown =>
      widget.products.length > _maxPills || widget.products.any((p) => p.name.length > _maxPillNameLength);

  @override
  void initState() {
    super.initState();
    _productId = widget.products.isEmpty ? null : widget.products.first.productId;
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    final s = AppStrings.of(context);
    final productId = _productId;
    final quantity = int.tryParse(_quantity.text.trim());
    final invalid = validateQuantity(quantity);
    if (productId == null) return;
    if (invalid != null) {
      setState(() => _error = s.violation(invalid));
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onSubmit(productId, quantity!, _day);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == null) {
        _quantity.clear();
      } else {
        _error = s.violation(result);
      }
    });
  }

  Future<void> _pickDay() async {
    final s = AppStrings.of(context);
    final today = dateOnly(DateTime.now());
    final first = widget.earliestDay.isAfter(today) ? today : dateOnly(widget.earliestDay);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(first) ? first : _day,
      firstDate: first,
      lastDate: today, // never the future: you log work that is done
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      confirmText: s.ok,
      cancelText: s.cancel,
    );
    if (picked != null) setState(() => _day = dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isToday = isSameDay(_day, DateTime.now());

    final form = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: widget.bare ? const SizedBox.shrink() : Caption(widget.title ?? s.logUnitsTitle)),
              const SizedBox(width: 8),
              // The day the work was done: "Today" unless changed.
              // (Flexible: a pill needs a width limit inside a row.)
              Flexible(
                child: Pill(
                  label: s.dayLabel(_day),
                  icon: Icons.calendar_today_outlined,
                  selected: !isToday, // highlighted when logging for another day
                  onTap: _pickDay,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.header != null) ...[widget.header!, const SizedBox(height: 12)],
          if (_useDropdown)
            // No "Product" label: the pills version has none either, and the
            // card caption already says what is being logged.
            PickerField<String>(
              value: _productId ?? widget.products.first.productId,
              sheetTitle: s.product,
              searchHint: s.searchProducts,
              options: [
                for (final p in widget.products)
                  PickerOption(value: p.productId, title: p.name, subtitle: s.perUnit(p.rateCents)),
              ],
              onChanged: (id) => setState(() => _productId = id),
            )
          else
            PillChips<String>(
              options: [for (final p in widget.products) (p.productId, p.name)],
              selected: _productId ?? '',
              onSelected: (id) => setState(() => _productId = id),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            style: AppText.number,
            decoration: AppTheme.input(label: s.quantity).copyWith(errorText: _error, errorMaxLines: 3),
            onSubmitted: (_) => _busy ? null : _submit(),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : Text(s.logButton),
          ),
          if (widget.onFill != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _busy ? null : widget.onFill,
              icon: const Icon(Icons.content_copy_rounded, size: 18),
              label: Text(s.fillFromWeek),
            ),
          ],
        ],
      );
    return widget.bare ? form : AppCard(child: form);
  }
}
