import 'package:material_ui/material_ui.dart';

/// Forest green for text, primary actions and the kitchen awning.
const brand = Color(0xff203e1b);
const brandSoft = Color(0xff35592e);

/// Page background and the solid surface that sits on top of it.
const paper = Color(0xffeceae7);
const card = Color(0xfffbfaf8);

/// Lime marks the customer awning and whatever is currently active.
const lime = Color(0xffd8da8e);
const limeDeep = Color(0xffc3c76a);
const leaf = Color(0xff5f7a3a);

/// Tomato is reserved for things that need attention.
const tomato = Color(0xffb23c26);
const rose = Color(0xffefd7cf);
const danger = Color(0xff632b21);
const muted = Color(0xff4f5c4a);
const hairline = Color(0x24203e1b);

/// The variable font shipped with this package. Component text styles replace
/// the inherited style, so they have to name the family themselves.
const foodieFont = 'packages/foodie_ui/Instrument Sans';

bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

ThemeData foodieTheme() {
  const buttonText = TextStyle(
    fontFamily: foodieFont,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
  );
  UnderlineInputBorder fieldBorder(BorderSide side) => UnderlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: side,
  );
  return ThemeData(
    fontFamily: foodieFont,
    scaffoldBackgroundColor: paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      primary: brand,
      onPrimary: card,
      error: tomato,
      surface: paper,
      onSurface: brand,
      onSurfaceVariant: muted,
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 34,
        height: 1.1,
        letterSpacing: -.6,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: TextStyle(
        fontSize: 27,
        height: 1.15,
        letterSpacing: -.4,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        height: 1.25,
        letterSpacing: -.2,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        height: 1.25,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.35),
      bodyMedium: TextStyle(fontSize: 16, height: 1.35),
      bodySmall: TextStyle(fontSize: 14, height: 1.3),
    ).apply(bodyColor: brand, displayColor: brand, fontFamily: foodieFont),
    dividerTheme: const DividerThemeData(
      color: hairline,
      space: 24,
      thickness: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: brand),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brand,
        foregroundColor: card,
        disabledBackgroundColor: brand.withValues(alpha: .14),
        disabledForegroundColor: muted,
        minimumSize: const Size(44, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: card,
        foregroundColor: brand,
        minimumSize: const Size(44, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: const BorderSide(color: hairline),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brand,
        minimumSize: const Size(44, 48),
        shape: buttonShape,
        textStyle: buttonText.copyWith(fontSize: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      labelStyle: const TextStyle(color: muted),
      hintStyle: const TextStyle(color: muted),
      border: fieldBorder(BorderSide.none),
      enabledBorder: fieldBorder(BorderSide.none),
      disabledBorder: fieldBorder(BorderSide.none),
      focusedBorder: fieldBorder(const BorderSide(color: brand, width: 2)),
      errorBorder: fieldBorder(const BorderSide(color: tomato, width: 2)),
      focusedErrorBorder: fieldBorder(
        const BorderSide(color: tomato, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: foodieFont,
        color: brand,
        fontSize: 23,
        height: 1.2,
        letterSpacing: -.3,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: foodieFont,
        color: muted,
        fontSize: 16,
        height: 1.35,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: card,
      showDragHandle: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brand,
      elevation: 0,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentTextStyle: const TextStyle(
        fontFamily: foodieFont,
        color: card,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? brand
            : const Color(0xffb4bcae),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
