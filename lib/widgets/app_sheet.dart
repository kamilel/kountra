import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// Opens a bottom sheet the same way everywhere (job, period and other
/// pickers): full width, above the floating tab bar, a drag handle, iPhone
/// corners, and as tall as its content - at most 3/4 of the screen, then
/// the list scrolls. Every picker therefore opens, sizes and closes alike.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  final screen = MediaQuery.of(context).size;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true, // above the floating tab bar, not under it
    isScrollControlled: true, // lets the sheet decide its own height (up to the limit below)
    showDragHandle: true,
    backgroundColor: AppColors.card,
    constraints: BoxConstraints(maxWidth: screen.width, maxHeight: screen.height * 0.75),
    shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radius))),
    builder: builder,
  );
}

/// The inside of a picker sheet: a title, an optional field under it (e.g.
/// search), then the options. Only the options scroll.
class AppSheetBody extends StatelessWidget {
  const AppSheetBody({super.key, required this.title, required this.children, this.header});

  final String title;
  final Widget? header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      // Keeps the sheet above the on-screen keyboard.
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min, // as tall as the content
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(title, style: AppText.headline.copyWith(fontSize: 22)),
          ),
          if (header != null) ...[
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: header),
            const SizedBox(height: 8),
          ],
          Flexible(
            child: ListView(
              shrinkWrap: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + media.padding.bottom),
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
