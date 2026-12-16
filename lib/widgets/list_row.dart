import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/label_value_row.dart';

/// A clean list row: a round leading badge (icon or initials), title and
/// subtitle, and a value or chevron on the right. Rows are separated by
/// space, not lines.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.initials,
    this.trailing,
    this.onTap,
    this.badgeColor = AppColors.accentSoft,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? initials;
  final String? trailing;
  final VoidCallback? onTap;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final titles = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.body.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) Text(subtitle!, style: AppText.small),
      ],
    );
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            if (icon != null || initials != null) ...[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle),
                child: icon != null
                    ? Icon(icon, size: 20, color: AppColors.dark)
                    : Text(initials!, style: AppText.small.copyWith(color: AppColors.dark, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: trailing == null
                  ? titles
                  : EdgeRow(
                      baseline: false,
                      leading: titles,
                      trailing: Text(trailing!, textAlign: TextAlign.end, style: AppText.body.copyWith(fontWeight: FontWeight.w800)),
                    ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ],
        ),
      ),
    );
  }
}
