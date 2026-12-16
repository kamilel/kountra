import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// The big title of a detail screen that can be tapped to jump to another
/// item of the same kind (job, product, worker) - with a ⇅ icon so it's
/// clear it's tappable. Same look on worker and admin screens.
class SwitchTitle extends StatelessWidget {
  const SwitchTitle({super.key, required this.title, required this.hint, required this.onTap, this.style});

  final String title;

  /// What the tap does, for screen readers and the tooltip ("Switch job").
  final String hint;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      hint: hint,
      child: Tooltip(
        message: hint,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: style ?? AppText.headline.copyWith(fontSize: 24))),
              const Padding(
                padding: EdgeInsets.only(top: 4, left: 8),
                child: Icon(Icons.unfold_more, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
