import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// On a wide screen (the browser), centers the app in a phone-width column.
/// On a phone or the iOS Simulator it has no visible effect.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  static const maxWidth = 480.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFE2E6EE),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: ColoredBox(color: AppColors.background, child: child),
        ),
      ),
    );
  }
}
