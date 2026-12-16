import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_sheet.dart';
import 'package:production_tracker/widgets/search_field.dart';

/// One choice in a [showSearchPicker] sheet.
class PickerOption<T> {
  const PickerOption({required this.value, required this.title, this.subtitle});

  final T value;
  final String title;

  /// Second line, e.g. the rate "€0.95 / unit".
  final String? subtitle;
}

/// A searchable list in a bottom sheet - used instead of a dropdown when
/// the list can get long (products). The list filters as you type.
///
/// Opens on the ROOT navigator, i.e. above the floating tab bar. (A
/// dropdown or a sheet opened inside a tab is drawn under the bar, which
/// hid the last options.)
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required String searchHint,
  required List<PickerOption<T>> options,
  T? selected,
}) {
  return showAppSheet<T>(
    context,
    builder: (context) => _SearchPickerSheet<T>(
      title: title,
      searchHint: searchHint,
      options: options,
      selected: selected,
    ),
  );
}

class _SearchPickerSheet<T> extends StatefulWidget {
  const _SearchPickerSheet({required this.title, required this.searchHint, required this.options, this.selected});

  final String title;
  final String searchHint;
  final List<PickerOption<T>> options;
  final T? selected;

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  final _search = TextEditingController();

  /// With a long list the keyboard opens straight away, so you can type.
  bool get _manyOptions => widget.options.length > 8;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final matches = widget.options.where((o) => matchesQuery(o.title, _search.text)).toList();

    return AppSheetBody(
      title: widget.title,
      header: SearchField(controller: _search, hint: widget.searchHint, autofocus: _manyOptions),
      children: [
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(s.noMatches, style: AppText.small),
          ),
        for (final option in matches)
          ListTile(
            shape: AppTheme.cardShape(14),
            tileColor: option.value == widget.selected ? AppColors.accentSoft : null,
            title: Text(
              option.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: option.subtitle == null ? null : Text(option.subtitle!, style: AppText.small),
            trailing: option.value == widget.selected ? const Icon(Icons.check, color: AppColors.accent) : null,
            onTap: () => Navigator.of(context).pop(option.value),
          ),
      ],
    );
  }
}

/// Looks like the app's other fields; tapping opens a [showSearchPicker].
/// Shows the chosen option's title and subtitle. [label] = null hides the
/// floating label (the log form doesn't need one).
class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.sheetTitle,
    required this.searchHint,
    this.label,
    this.enabled = true,
  });

  final List<PickerOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String sheetTitle;
  final String searchHint;
  final String? label;

  /// false = shows the value but can't be changed (e.g. product with entries).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final chosen = options.where((o) => o.value == value);
    final option = chosen.isEmpty ? null : chosen.first;

    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.fieldRadius),
      onTap: !enabled
          ? null
          : () async {
              FocusScope.of(context).unfocus(); // close the keyboard of other fields
              final picked = await showSearchPicker<T>(
                context,
                title: sheetTitle,
                searchHint: searchHint,
                options: options,
                selected: value,
              );
              if (picked != null) onChanged(picked);
            },
      child: InputDecorator(
        decoration: AppTheme.input(label: label).copyWith(
          suffixIcon: enabled ? const Icon(Icons.expand_more, color: AppColors.dark) : null,
        ),
        isEmpty: option == null,
        child: option == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(option.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body),
                  if (option.subtitle != null) Text(option.subtitle!, style: AppText.small),
                ],
              ),
      ),
    );
  }
}
