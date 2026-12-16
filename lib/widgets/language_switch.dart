import 'package:flutter/material.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/widgets/pill_chips.dart';

/// English / Lithuanian choice as pills. [compact] shows "EN" / "LT".
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final locale = AppScope.of(context).locale;
    return ListenableBuilder(
      listenable: locale,
      builder: (context, _) => PillChips<String>(
        options: [('en', compact ? 'EN' : 'English'), ('lt', compact ? 'LT' : 'Lietuvių')],
        selected: locale.locale.languageCode,
        onSelected: (code) => locale.setLocale(Locale(code)),
      ),
    );
  }
}
