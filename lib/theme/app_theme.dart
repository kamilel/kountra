import 'package:flutter/material.dart';

/// All colors in one place. Change them here and the whole app follows.
///
/// Standard light app look: white screens, white cards lifted by a soft
/// shadow, navy ONLY for text, blue for everything that is "a shape"
/// (buttons, selected tab, rings, bars, chart lines), and a light blue
/// gradient on a few hero cards. Status: teal = on track, pink-red = at risk.
class AppColors {
  static const background = Colors.white; // screen background
  static const card = Colors.white;
  static const dark = Color(0xFF1C2333); // text and icons only
  static const accent = Color(0xFF2F66E8); // buttons, selected tab, rings, bars, chart lines
  static const accentLight = Color(0xFF9DB8F7); // secondary marks (projected line, other days' bars)
  static const accentSoft = Color(0xFFEAF0FD); // tonal backgrounds (selected pills, worked days)
  static const muted = Color(0xFF8A93A5); // labels, secondary text
  static const line = Color(0xFFEBEEF3); // chart tracks, dividers, empty bars, pill outlines
  static const fieldFill = Color(0xFFF4F6FA); // text field background
  static const neutralSoft = Color(0xFFF2F4F8); // future days, neutral tags

  // Status. "Mark" = the bright color for charts, dots, bars and lines.
  // The plain name is a darker shade of the same hue for TEXT and icons,
  // because the bright ones are too light to read as small text on white.
  static const dangerMark = Color(0xFFEC5A7A); // rgb(236, 90, 122)
  static const danger = Color(0xFFC93A5C); // "at risk", errors - text/icons
  static const dangerSoft = Color(0xFFFDEBEF);
  static const successMark = Color(0xFF59C2AE); // rgb(89, 194, 174)
  static const success = Color(0xFF1A7F6D); // "on track" - text/icons
  static const successSoft = Color(0xFFE4F6F2);

  static const shadow = Color(0x121C2333); // soft card shadow (7% navy)
  static const shadowEdge = Color(0x0A1C2333); // tight shadow that gives white cards a crisp edge
  static const accentFill = Color(0x1F2F66E8); // area under line charts (12% accent)

  // ---- hero gradient (used by AppCard(gradient: true)) ----
  static const gradientStart = Color(0xFF3D74F2); // top-left
  static const gradientMid = Color(0xFF5A8CF7);
  static const gradientEnd = Color(0xFF8AADFF); // bottom-right
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientStart, gradientMid, gradientEnd],
  );
  static const heroShadow = Color(0x332F66E8); // blue-tinted glow under gradient cards

  // ---- text and marks ON the gradient ----
  static const onHero = Colors.white;
  static const onHeroMuted = Color(0xD9FFFFFF); // 85% white: labels, notes
  static const onHeroTrack = Color(0x33FFFFFF); // 20% white: bar tracks, dividers
}

/// Two-layer shadow for white cards on a white screen: a wide soft one and
/// a tight one for a crisp edge (the usual "elevation 1" look).
const cardShadows = [
  BoxShadow(color: AppColors.shadow, blurRadius: 20, offset: Offset(0, 6)),
  BoxShadow(color: AppColors.shadowEdge, blurRadius: 2, offset: Offset(0, 0.5)),
];

/// Text styles. Big bold numbers carry the screens; labels are small.
class AppText {
  static const _family = 'Inter';

  /// Hero numbers ("€124.80").
  static const display = TextStyle(
    fontFamily: _family,
    fontSize: 38,
    height: 1.1,
    fontWeight: FontWeight.w700,
    color: AppColors.dark,
    letterSpacing: -1,
  );

  /// Secondary big numbers.
  static const number = TextStyle(
    fontFamily: _family,
    fontSize: 24,
    height: 1.15,
    fontWeight: FontWeight.w700,
    color: AppColors.dark,
    letterSpacing: -0.5,
  );

  /// Screen headlines ("Hello, Jonas").
  static const headline = TextStyle(
    fontFamily: _family,
    fontSize: 28,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: AppColors.dark,
    letterSpacing: -0.5,
  );

  static const title = TextStyle(
    fontFamily: _family,
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.dark,
  );

  static const body = TextStyle(
    fontFamily: _family,
    fontSize: 15,
    height: 1.4,
    fontWeight: FontWeight.w500,
    color: AppColors.dark,
  );

  static const small = TextStyle(
    fontFamily: _family,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );

  /// Small spaced-out uppercase labels ("EARNED TODAY").
  static const caption = TextStyle(
    fontFamily: _family,
    fontSize: 11,
    height: 1.3,
    fontWeight: FontWeight.w700,
    color: AppColors.muted,
    letterSpacing: 1.2,
  );
}

class AppTheme {
  /// Card corners: iPhone-style "continuous" corners (a squircle, not a
  /// circle arc - see [cardShape]) with the radius of iOS widgets.
  static const radius = 22.0;

  /// The iPhone corner shape for cards, sheets and dialogs.
  static RoundedSuperellipseBorder cardShape([double r = radius]) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r));
  static const fieldRadius = 16.0;

  /// Space at the bottom of tab screens, so content can scroll above the
  /// floating navigation bar.
  static const bottomBarSpace = 112.0;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      primary: AppColors.accent,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      surface: AppColors.card,
      onSurface: AppColors.dark,
      error: AppColors.danger,
    ).copyWith(
      surfaceTint: Colors.transparent,
      secondaryContainer: AppColors.accentSoft,
      onSecondaryContainer: AppColors.dark,
    );

    const stadium = StadiumBorder();

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.dark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title,
      ),
      // Primary buttons: blue pills, full width.
      // Note: a full-width button must not be placed directly inside a Row.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.neutralSoft,
          minimumSize: const Size.fromHeight(54),
          shape: stadium,
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.dark,
          side: const BorderSide(color: AppColors.line, width: 1.5),
          backgroundColor: AppColors.card,
          minimumSize: const Size.fromHeight(54),
          shape: stadium,
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.dark,
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.line,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, space: 1, thickness: 1),
      // Keep calendars clean and white (Material 3 tints them by default).
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: AppColors.accent,
        headerForegroundColor: Colors.white,
        rangePickerBackgroundColor: Colors.white,
        rangePickerSurfaceTintColor: Colors.transparent,
        rangeSelectionBackgroundColor: AppColors.accentSoft,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.dark,
        shape: StadiumBorder(),
      ),
    );
  }

  /// Standard look for text fields: soft filled pill, accent outline when focused.
  static InputDecoration input({String? label, IconData? icon}) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
          borderSide: width == 0 ? BorderSide.none : BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      // Every text in a field uses the app font explicitly (otherwise
      // Flutter falls back to its own default sizes for the floating label,
      // the 0/60 counter and errors, which looked like a different font).
      labelStyle: AppText.body.copyWith(color: AppColors.muted),
      // The label is a placeholder only: it shows while the field is empty
      // and disappears once there is a value (no small label above it).
      floatingLabelBehavior: FloatingLabelBehavior.never,
      hintStyle: AppText.body.copyWith(color: AppColors.muted),
      counterStyle: AppText.small.copyWith(fontSize: 12),
      errorStyle: AppText.small.copyWith(color: AppColors.danger),
      helperStyle: AppText.small,
      prefixIcon: icon == null ? null : Icon(icon, color: AppColors.muted, size: 20),
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(Colors.transparent, 0),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(AppColors.accent, 1.5),
      errorBorder: border(AppColors.danger, 1.5),
      focusedErrorBorder: border(AppColors.danger, 1.5),
    );
  }
}
