import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// Shows a spinner while loading, an error with "Try again" if loading failed,
/// and [builder]'s content once data is there. While new data loads (e.g. after
/// a filter change), the old content stays and a thin bar runs along the top.
/// Every data screen uses this, so these states look the same everywhere.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.controller, required this.builder});

  final AsyncController<T> controller;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return switch (controller.state) {
          Loading<T>() => const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
            ),
          Failed<T>() => ErrorView(onRetry: controller.load),
          Loaded<T>(:final data) => Stack(
              children: [
                builder(context, data),
                if (controller.showsProgressLine)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(minHeight: 2, color: AppColors.accent),
                  ),
              ],
            ),
        };
      },
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(s.loadError, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: Text(s.retry)),
          ],
        ),
      ),
    );
  }
}
