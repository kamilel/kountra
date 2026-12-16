import 'package:flutter/material.dart';

import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';

/// "On track" / "At risk" / "Complete" / "No data yet".
/// Always an icon AND a word, never color alone (readable for color-blind users).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final ForecastStatus status;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final (IconData icon, Color color, Color background) = switch (status) {
      ForecastStatus.onTrack => (Icons.check_circle_outline, AppColors.success, AppColors.successSoft),
      ForecastStatus.atRisk => (Icons.warning_amber_rounded, AppColors.danger, AppColors.dangerSoft),
      ForecastStatus.done => (Icons.task_alt, AppColors.dark, AppColors.neutralSoft),
      ForecastStatus.noData => (Icons.hourglass_empty, AppColors.muted, AppColors.neutralSoft),
    };
    return TagPill(icon: icon, label: s.forecastStatus(status), color: color, background: background);
  }
}

/// A small rounded tag with an icon and a word.
class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.icon, required this.label, required this.color, required this.background});

  final IconData icon;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.small.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// A tappable accent-colored callout pill, e.g. "2 need attention ›".
class Callout extends StatelessWidget {
  const Callout({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentSoft,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label, style: AppText.small.copyWith(color: AppColors.dark, fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.dark),
            ],
          ),
        ),
      ),
    );
  }
}
