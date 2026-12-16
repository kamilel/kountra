import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// A dark pill message that floats at the bottom of ONE screen (unlike a
/// SnackBar, it belongs to the screen: it disappears when the user leaves).
/// Optional accent-colored action, e.g. "Undo".
class FeedbackBanner extends StatelessWidget {
  const FeedbackBanner({super.key, required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.dark,
      elevation: 6,
      shadowColor: AppColors.shadow,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(message, style: AppText.body.copyWith(color: Colors.white)),
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: Text(actionLabel!),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shows a short confirmation as a SnackBar without an action
/// (those always disappear by themselves).
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
}
