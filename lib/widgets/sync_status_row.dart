import 'package:flutter/material.dart';

import 'package:production_tracker/data/offline/upload_queue.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/sync_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/list_row.dart';

/// Profile > Account: the real sync status, updating by itself.
///   - entries the server refused (shown first: the worker must know)
///   - entries still waiting on the phone (tap = try uploading now)
///   - otherwise "All entries synced"
class SyncStatusRow extends StatelessWidget {
  const SyncStatusRow({super.key, required this.uploads, required this.onRetry});

  final UploadQueue uploads;

  /// Upload now (and refresh the data).
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return ListenableBuilder(
      listenable: uploads,
      builder: (context, _) {
        final rejected = uploads.rejected;
        if (rejected.isNotEmpty) {
          return ListRow(
            icon: Icons.error_outline,
            title: s.notSaved(rejected.fold<int>(0, (n, r) => n + r.upload.rows.length)),
            subtitle: s.tapForDetails,
            badgeColor: AppColors.dangerSoft,
            onTap: () => _showRejected(context),
          );
        }
        final waiting = uploads.pendingEntries;
        if (waiting > 0) {
          return ListRow(
            icon: Icons.cloud_upload_outlined,
            title: s.waitingToUpload(waiting),
            subtitle: uploads.isUploading ? s.uploading : s.uploadsWhenOnline,
            badgeColor: AppColors.accentSoft,
            onTap: uploads.isUploading ? null : onRetry,
          );
        }
        return ListRow(icon: Icons.cloud_done_outlined, title: s.allSynced, subtitle: s.sync, badgeColor: AppColors.neutralSoft);
      },
    );
  }

  Future<void> _showRejected(BuildContext context) async {
    final s = AppStrings.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: AppTheme.cardShape(),
        title: Text(s.notSavedTitle, style: AppText.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.notSavedExplain, style: AppText.small),
              for (final r in uploads.rejected) ...[
                const SizedBox(height: 12),
                Text(
                  s.uploadSummary(r.upload.units, r.upload.products, r.upload.firstDay),
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(s.violation(r.violation), style: AppText.small),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(s.understood)),
        ],
      ),
    );
    await uploads.dismissRejected(); // read: the message goes away
  }
}
