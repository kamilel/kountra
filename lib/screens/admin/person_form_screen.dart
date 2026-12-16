import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/state/async_controller.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/async_view.dart';
import 'package:production_tracker/widgets/page.dart';
import 'package:production_tracker/widgets/pill_chips.dart';
import 'package:production_tracker/widgets/caption.dart';

/// Create a person (no [personId]) or edit one.
/// A PIN is required for new people; when editing, an empty PIN keeps the old one.
class PersonFormScreen extends StatefulWidget {
  const PersonFormScreen({super.key, this.personId});

  final String? personId;

  bool get isEdit => personId != null;

  @override
  State<PersonFormScreen> createState() => _PersonFormScreenState();
}

class _PersonFormScreenState extends State<PersonFormScreen> {
  late final AppServices _services;
  late final AsyncController<WorkerAdminDetail?> _controller;
  final _fullName = TextEditingController();
  final _username = TextEditingController();
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  Role _role = Role.worker;
  bool _initialised = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _services = AppScope.of(context);
    final id = widget.personId;
    _controller = AsyncController(
      fetch: () async => id == null ? null : await _services.repository.workerAdminDetail(id),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _fullName.dispose();
    _username.dispose();
    _phone.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _initFrom(WorkerAdminDetail? detail) {
    if (_initialised) return;
    _initialised = true;
    if (detail != null) {
      _fullName.text = detail.person.fullName;
      _username.text = detail.person.username;
      _phone.text = detail.person.phone;
      _role = detail.person.role;
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    final s = AppStrings.of(context);
    final router = GoRouter.of(context);
    final tab = Routes.tabRoot(GoRouterState.of(context).matchedLocation);
    final messenger = ScaffoldMessenger.of(context);
    final session = _services.session;
    final draft = PersonDraft(
      fullName: _fullName.text,
      username: _username.text,
      phone: _phone.text,
      role: _role,
      pin: _pin.text,
    );

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.isEdit) {
        final id = widget.personId!;
        await _services.repository.updatePerson(id, draft, actingAdminId: session.currentUser!.id);
        // Editing yourself: refresh your name in the app.
        if (id == session.currentUser?.id) {
          final updated = await _services.repository.workerAdminDetail(id);
          if (updated != null) session.updateCurrentUser(updated.person);
        }
        router.pop();
      } else {
        final id = await _services.repository.createPerson(draft);
        router.pushReplacement(Routes.worker(tab, id)); // the form is replaced by the new worker
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.saved), duration: const Duration(seconds: 3)));
    } on RuleException catch (e) {
      if (mounted) setState(() => _error = s.violation(e.violation));
    } catch (_) {
      if (mounted) setState(() => _error = s.violation(RuleViolation.unknown));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isSelf = widget.personId == _services.session.currentUser?.id;

    return DetailPage(
      body: AsyncView<WorkerAdminDetail?>(
        controller: _controller,
        builder: (context, detail) {
          _initFrom(detail);
          if (widget.isEdit && detail == null) return Center(child: Text(s.notFound));
          return DetailScroll(
            children: [
              Text(widget.isEdit ? s.editWorker : s.newWorker, style: AppText.headline.copyWith(fontSize: 24)),
              gap,
              TextField(
                controller: _fullName,
                maxLength: maxNameLength,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: AppTheme.input(label: s.fullName, icon: Icons.person_outline),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _username,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._-]'))],
                decoration: AppTheme.input(label: s.username, icon: Icons.badge_outlined),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: AppTheme.input(label: s.phoneOptional, icon: Icons.phone_outlined),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: AppTheme.input(label: widget.isEdit ? s.pinKeep : s.pinNew, icon: Icons.lock_outline),
              ),
              const SizedBox(height: 8),
              Caption(s.role),
        gapSmall,
              // You can't change your own role (so you can't lock yourself out).
              IgnorePointer(
                ignoring: isSelf,
                child: Opacity(
                  opacity: isSelf ? 0.5 : 1,
                  child: PillChips<Role>(
                    options: [(Role.worker, s.roleWorker), (Role.admin, s.roleAdmin)],
                    selected: _role,
                    onSelected: (r) => setState(() => _role = r),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_error != null) ...[
                Text(_error!, style: AppText.body.copyWith(color: AppColors.danger)),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(widget.isEdit ? s.saveChanges : s.createWorker),
              ),
            ],
          );
        },
      ),
    );
  }
}
