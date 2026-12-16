import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// A tab's main screen: no top bar (the bottom bar shows where you are),
/// content scrolls under the status bar area safely and above the floating
/// bottom bar.
///
/// Uses a single scroll view with a known height (not a lazy list), so the
/// scroll bar keeps a steady length. Long lists inside are paged instead.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.children, this.onRefresh});

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, // scrolling closes the keyboard
      padding: const EdgeInsets.fromLTRB(20, 12, 20, AppTheme.bottomBarSpace),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: onRefresh == null ? scroll : RefreshIndicator(onRefresh: onRefresh!, child: scroll),
      ),
    );
  }
}

/// A detail screen opened from a list: a slim top bar with a round back
/// button (and optional actions); the big title lives in the content.
class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.body, this.actions = const [], this.overlay});

  /// Usually a [DetailScroll].
  final Widget body;
  final List<Widget> actions;

  /// Something floating above the content (e.g. the Undo banner).
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: canPop ? const Padding(padding: EdgeInsets.only(left: 16), child: RoundBackButton()) : null,
        actions: [...actions, const SizedBox(width: 12)],
      ),
      body: overlay == null ? body : Stack(children: [body, overlay!]),
    );
  }
}

/// The scrolling content of a detail screen.
class DetailScroll extends StatelessWidget {
  const DetailScroll({super.key, required this.children, this.bottomSpace = AppTheme.bottomBarSpace});

  final List<Widget> children;
  final double bottomSpace;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, // scrolling closes the keyboard
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomSpace),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// A round white button with an icon (back, edit, add...).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  /// Filled = blue accent (for the main "add" action).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppColors.accent : AppColors.neutralSoft, // light grey circle on white
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: filled ? Colors.white : AppColors.dark),
          ),
        ),
      ),
    );
  }
}

class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: RoundIconButton(
        icon: Icons.arrow_back,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

/// THE spacing between blocks on every screen: cards, sections, list items,
/// cards side by side. One value everywhere, so all screens look even.
const kGap = 16.0;
const gap = SizedBox(height: kGap);

/// Between a section caption ("RECENT JOBS") and its content.
const gapSmall = SizedBox(height: 8);
