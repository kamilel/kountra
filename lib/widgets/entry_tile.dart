import 'package:flutter/material.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/label_value_row.dart';

/// One log entry: "50 × Napkin", rate and time (and worker on admin screens),
/// amount and sync status. Admin screens pass [onCorrect]/[onRemove] to get
/// a ⋮ menu; workers never get one (they only have Undo right after logging).
class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry, this.onCorrect, this.onRemove});

  final EntryView entry;
  final VoidCallback? onCorrect;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final hasMenu = entry.canCorrect && (onCorrect != null || onRemove != null);

    final details = [
      if (entry.workerName != null) entry.workerName!,
      s.perUnit(entry.rateCents),
      // Normally just the time. Filled in on a later day: the work day plus
      // when it was typed in, so the admin sees backfilled entries at once.
      if (entry.filledLater) ...[s.shortDate(entry.workDate), s.loggedOn(entry.loggedAt)] else s.entryTime(entry.loggedAt),
      if (entry.enteredByName != null) s.enteredBy(entry.enteredByName!),
      if (entry.edited) s.edited,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Tooltip(
            message: entry.synced ? s.synced : s.notSynced,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: entry.synced ? AppColors.neutralSoft : AppColors.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                entry.synced ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                size: 18,
                color: entry.synced ? AppColors.muted : AppColors.accent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: EdgeRow(
              baseline: false,
              spacing: 8,
              leading: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.number(entry.quantity)} × ${entry.productName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(details, style: AppText.small),
                ],
              ),
              trailing: Text(
                s.money(entry.amountCents),
                textAlign: TextAlign.end,
                style: AppText.body.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (hasMenu)
            PopupMenuButton<VoidCallback>(
              useRootNavigator: true, // menu opens above the floating tab bar
              icon: const Icon(Icons.more_vert, color: AppColors.dark),
              color: Colors.white,
              shape: AppTheme.cardShape(14),
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                if (onCorrect != null) PopupMenuItem(value: onCorrect, child: Text(s.correctEntry)),
                if (onRemove != null) PopupMenuItem(value: onRemove, child: Text(s.removeEntry)),
              ],
            ),
        ],
      ),
    );
  }
}
