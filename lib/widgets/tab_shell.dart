import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// One bottom-bar tab.
class TabSpec {
  const TabSpec({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;
  final IconData selectedIcon;

  /// Shown small under the icon, and read out by screen readers.
  final String Function(AppStrings s) label;
}

final workerTabs = <TabSpec>[
  TabSpec(icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: (s) => s.tabHome),
  TabSpec(icon: Icons.work_outline, selectedIcon: Icons.work_rounded, label: (s) => s.tabJobs),
  TabSpec(icon: Icons.payments_outlined, selectedIcon: Icons.payments_rounded, label: (s) => s.tabEarnings),
  TabSpec(icon: Icons.person_outline, selectedIcon: Icons.person_rounded, label: (s) => s.tabProfile),
];

final adminTabs = <TabSpec>[
  TabSpec(icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: (s) => s.tabHome),
  TabSpec(icon: Icons.work_outline, selectedIcon: Icons.work_rounded, label: (s) => s.tabJobs),
  TabSpec(icon: Icons.groups_outlined, selectedIcon: Icons.groups_rounded, label: (s) => s.tabWorkers),
  TabSpec(icon: Icons.person_outline, selectedIcon: Icons.person_rounded, label: (s) => s.tabProfile),
];

/// The frame around the tabs: the current tab's screen plus a floating
/// "liquid glass" bar, like iPhone apps: frosted and see-through (the
/// content blurs behind it), a bright rim, and a soft highlight that glides
/// to the tapped tab with a little springy overshoot.
/// Each tab keeps its own screen stack (go_router's StatefulShellRoute), so
/// switching tabs and back returns you to where you were.
class TabShell extends StatelessWidget {
  const TabShell({super.key, required this.navigationShell, required this.tabs});

  final StatefulNavigationShell navigationShell;
  final List<TabSpec> tabs;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final current = navigationShell.currentIndex;
    return Scaffold(
      extendBody: true, // content scrolls behind the floating bar (and shows through it)
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: _GlassBar(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot = constraints.maxWidth / tabs.length;
                return SizedBox(
                  height: 58,
                  child: Stack(
                    children: [
                      // The highlight behind the selected tab.
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        left: slot * current,
                        top: 0,
                        bottom: 0,
                        width: slot,
                        child: const DecoratedBox(
                          decoration: ShapeDecoration(
                            color: _GlassBar.highlight,
                            shape: StadiumBorder(),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < tabs.length; i++)
                            SizedBox(
                              width: slot,
                              child: _TabButton(
                                tab: tabs[i],
                                label: tabs[i].label(s),
                                selected: i == current,
                                // Tapping the current tab again goes back to that tab's first screen.
                                onTap: () => navigationShell.goBranch(i, initialLocation: i == current),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The frosted, see-through capsule.
class _GlassBar extends StatelessWidget {
  const _GlassBar({required this.child});

  final Widget child;

  static const highlight = Color(0x1F2F66E8); // 12% accent
  static const _tintTop = Color(0xD9FFFFFF); // 85% white
  static const _tintBottom = Color(0xA6FFFFFF); // 65% white
  static const _rim = Color(0xE6FFFFFF); // bright edge, like light on glass
  static const _shadow = Color(0x241C2333);

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder(side: BorderSide(color: _rim, width: 1));
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        shadows: [BoxShadow(color: _shadow, blurRadius: 30, offset: Offset(0, 10))],
      ),
      child: ClipPath(
        clipper: const ShapeBorderClipper(shape: StadiumBorder()),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              shape: shape,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_tintTop, _tintBottom],
              ),
            ),
            child: Padding(padding: const EdgeInsets.all(6), child: child),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.label, required this.selected, required this.onTap});

  final TabSpec tab;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashColor: Colors.transparent, // the gliding highlight is the feedback
        highlightColor: Colors.transparent,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                selected ? tab.selectedIcon : tab.icon,
                key: ValueKey(selected),
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown, // long Lithuanian labels shrink instead of wrapping
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppText.caption.copyWith(
                    fontSize: 10,
                    letterSpacing: 0,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
