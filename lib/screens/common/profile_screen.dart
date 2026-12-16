import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/sync_strings.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/caption.dart';
import 'package:production_tracker/widgets/collapsible_card.dart';
import 'package:production_tracker/widgets/dialogs.dart';
import 'package:production_tracker/widgets/feedback_banner.dart';
import 'package:production_tracker/widgets/language_switch.dart';
import 'package:production_tracker/widgets/list_row.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/payroll_export_button.dart';
import 'package:production_tracker/widgets/sync_status_row.dart';

/// Profile tab, shared by workers and admins.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final services = AppScope.of(context);
    final session = services.session;
    final uploads = services.uploads;
    final user = session.currentUser;
    if (user == null) return const SizedBox.shrink(); // signing out
    final isWorker = user.role == Role.worker;

    return TabPage(
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
            child: Text(user.initials, style: AppText.headline.copyWith(color: AppColors.accent)),
          ),
        ),
        const SizedBox(height: 12),
        Text(user.fullName, textAlign: TextAlign.center, style: AppText.headline.copyWith(fontSize: 24)),
        Text(s.roleLabel(user.role), textAlign: TextAlign.center, style: AppText.small),
        gap,
        AppCard(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.account),
              const SizedBox(height: 4),
              ListRow(icon: Icons.badge_outlined, title: user.username, subtitle: s.username, badgeColor: AppColors.neutralSoft),
              if (user.phone.isNotEmpty)
                ListRow(icon: Icons.phone_outlined, title: user.phone, subtitle: s.phone, badgeColor: AppColors.neutralSoft),
              if (isWorker && uploads != null)
                SyncStatusRow(uploads: uploads, onRetry: () => services.repository.refresh().ignore())
              else if (isWorker)
                ListRow(icon: Icons.cloud_done_outlined, title: s.allSynced, subtitle: s.sync, badgeColor: AppColors.neutralSoft),
            ],
          ),
        ),
        gap,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.language),
              const SizedBox(height: 12),
              const LanguageSwitch(),
            ],
          ),
        ),
        if (!isWorker) ...[
          gap,
          const _PayrollCard(),
        ],
        if (isWorker) ...[
          gap,
          CollapsibleCard(
            title: s.howPay,
            children: [Text(s.howPayText, style: AppText.body)],
          ),
        ],
        gap,
        OutlinedButton.icon(
          onPressed: () => _signOut(context, services),
          icon: const Icon(Icons.logout),
          label: Text(s.signOut),
        ),
      ],
    );
  }
}

/// Signing out with entries still waiting on the phone: say so first.
/// (They are not lost: they upload the next time this person signs in here.)
Future<void> _signOut(BuildContext context, AppServices services) async {
  final waiting = services.uploads?.pendingEntries ?? 0;
  if (waiting > 0) {
    final s = AppStrings.of(context);
    final ok = await confirmDialog(
      context,
      title: s.signOutPendingTitle,
      message: s.signOutPending(waiting),
      confirmLabel: s.signOut,
      destructive: true,
    );
    if (!ok) return;
  }
  await services.session.signOut();
}

/// Admin only: which payroll months are closed, closing the next one, and
/// exporting a closed month's payroll as a spreadsheet file.
/// Once a month is closed (paid), workers can no longer log or fill work
/// for it; admins still can, to fix mistakes.
class _PayrollCard extends StatefulWidget {
  const _PayrollCard();

  @override
  State<_PayrollCard> createState() => _PayrollCardState();
}

class _PayrollCardState extends State<_PayrollCard> {
  late final AppServices _services;
  late final AsyncController<DateTime?> _closed;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    _closed = AsyncController(fetch: _services.repository.payrollClosedThrough, refreshOn: _services.repository);
  }

  @override
  void dispose() {
    _closed.dispose();
    super.dispose();
  }

  /// The month that would be closed next: the one after the last closed
  /// month, or last month if none is closed yet.
  DateTime _nextMonth(DateTime? closedThrough) {
    final today = dateOnly(DateTime.now());
    return closedThrough == null
        ? DateTime(today.year, today.month - 1, 1)
        : DateTime(closedThrough.year, closedThrough.month, closedThrough.day + 1);
  }

  Future<void> _close(DateTime month) async {
    final s = AppStrings.of(context);
    final ok = await confirmDialog(
      context,
      title: s.closeMonth(month),
      message: s.closeMonthConfirm(month),
      confirmLabel: s.closeMonth(month),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    var message = s.saved;
    try {
      await _services.repository.closeNextPayrollMonth();
    } on RuleException catch (e) {
      message = s.violation(e.violation);
    } catch (_) {
      message = s.violation(RuleViolation.unknown);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final payroll = _services.payroll;
    return AppCard(
      child: AsyncView<DateTime?>(
        controller: _closed,
        builder: (context, closedThrough) {
          final next = _nextMonth(closedThrough);
          final lastDayOfNext = DateTime(next.year, next.month + 1, 0);
          // Only a month that has fully ended can be closed.
          final canClose = lastDayOfNext.isBefore(dateOnly(DateTime.now()));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Caption(s.payroll),
              const SizedBox(height: 8),
              Text(
                closedThrough == null ? s.payrollNoneClosed : s.closedThrough(closedThrough),
                style: AppText.body,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy || !canClose ? null : () => _close(next),
                icon: const Icon(Icons.lock_outline),
                label: Text(s.closeMonth(next)),
              ),
              if (payroll != null) ...[
                const SizedBox(height: 8),
                PayrollExportButton(payroll: payroll, closedThrough: closedThrough),
              ],
            ],
          );
        },
      ),
    );
  }
}
