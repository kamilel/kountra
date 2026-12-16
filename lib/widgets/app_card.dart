import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// A white card with iPhone-style continuous corners, a very soft shadow and
/// no border. Tappable if [onTap] is given.
///
/// With [gradient] = true it becomes a blue "hero" card: gradient
/// background, blue glow, and everything inside that reads [CardTone]
/// (captions, numbers, mini bars, the line chart) switches to white.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.color = AppColors.card,
    this.padding = const EdgeInsets.all(20),
    this.radius = AppTheme.radius,
    this.shadow = true,
    this.gradient = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool shadow;
  final bool gradient;

  @override
  Widget build(BuildContext context) {
    final shape = AppTheme.cardShape(radius);
    final shadows = !shadow
        ? const <BoxShadow>[]
        : gradient
            ? const [BoxShadow(color: AppColors.heroShadow, blurRadius: 28, offset: Offset(0, 12))]
            : cardShadows;

    return DecoratedBox(
      // The shadow follows the same squircle shape as the card.
      decoration: ShapeDecoration(shape: shape, shadows: shadows),
      child: Material(
        color: gradient ? Colors.transparent : color,
        clipBehavior: Clip.antiAlias, // clips the gradient and the tap ripple to the shape
        shape: shape,
        child: Ink(
          decoration: gradient ? const BoxDecoration(gradient: AppColors.heroGradient) : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: padding,
              child: CardTone(onHero: gradient, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells widgets inside a card whether they sit on the blue gradient, so
/// they can pick white colors. Widgets outside any card get "not hero".
class CardTone extends InheritedWidget {
  const CardTone({super.key, required this.onHero, required super.child});

  final bool onHero;

  static bool isHero(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardTone>()?.onHero ?? false;

  @override
  bool updateShouldNotify(CardTone oldWidget) => oldWidget.onHero != onHero;
}
