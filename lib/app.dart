import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'package:production_tracker/app_services.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/router.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/phone_frame.dart';

class ProductionApp extends StatefulWidget {
  const ProductionApp({super.key});

  @override
  State<ProductionApp> createState() => _ProductionAppState();
}

class _ProductionAppState extends State<ProductionApp> {
  // Created once and kept, so hot reload and language changes don't reset navigation.
  late final AppServices _services = AppScope.of(context);
  late final GoRouter _router = buildRouter(_services.session);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild the app when the language changes.
    return ListenableBuilder(
      listenable: _services.locale,
      builder: (context, _) {
        return MaterialApp.router(
          onGenerateTitle: (context) => AppStrings.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: _services.locale.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const [
            AppStrings.delegate, // our own texts
            GlobalMaterialLocalizations.delegate, // built-in widget texts (date pickers etc.)
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: _router,
          // - Tapping anywhere outside a text field closes the keyboard
          //   (iPhone's number keyboard has no "Done" key). Taps on buttons
          //   and fields still go to them first.
          // - On a wide browser window, show the app in a phone-width column.
          builder: (context, child) => GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: PhoneFrame(child: child ?? const SizedBox.shrink()),
          ),
        );
      },
    );
  }
}
