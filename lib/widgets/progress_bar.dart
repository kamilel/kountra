import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// A rounded progress bar (0.0 - 1.0).
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.height = 6, this.color = AppColors.accent});

  final double value;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        color: color,
        backgroundColor: AppColors.line,
      ),
    );
  }
}
