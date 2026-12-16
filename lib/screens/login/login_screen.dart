import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/language_switch.dart';

/// Username + 6-digit PIN. Workers often have no work email, so a username
/// and PIN suits them better than email + password.
///
/// After a successful sign-in this screen does nothing else: the router
/// notices the session changed and opens the right home screen by itself.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); // close the keyboard
    final session = AppScope.of(context).session;
    final s = AppStrings.of(context);

    setState(() {
      _busy = true;
      _error = null;
    });

    String? problem;
    try {
      final ok = await session.signIn(_username.text, _pin.text);
      if (!ok) problem = s.invalidLogin;
    } on RuleException catch (e) {
      problem = s.violation(e.violation); // e.g. no internet
    } catch (_) {
      problem = s.violation(RuleViolation.unknown);
    }

    if (!mounted || problem == null) return; // on success the router takes over
    setState(() {
      _busy = false;
      _error = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: Alignment.centerRight, child: LanguageSwitch(compact: true)),
              const SizedBox(height: 40),
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  child: const Icon(Icons.checkroom, color: Colors.white, size: 40),
                ),
              ),
              const SizedBox(height: 20),
              Text(s.appTitle, textAlign: TextAlign.center, style: AppText.headline),
              const SizedBox(height: 4),
              Text(s.signInSubtitle, textAlign: TextAlign.center, style: AppText.small),
              const SizedBox(height: 32),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _username,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      style: AppText.body,
                      decoration: AppTheme.input(label: s.username, icon: Icons.person_outline),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pin,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: AppText.body,
                      decoration: AppTheme.input(label: s.pin, icon: Icons.lock_outline).copyWith(counterText: ''),
                      onSubmitted: (_) => _submit(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 4),
                      Text(_error!, style: AppText.small.copyWith(color: AppColors.danger)),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : () => _submit(),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                            )
                          : Text(s.signIn),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
