import 'package:material_ui/material_ui.dart';

const brand = Color(0xff203e1b);
const paper = Color(0xffeceae7);
const lime = Color(0xffd8da8e);
const muted = Color(0xff4f5c4a);
const rose = Color(0xffefd7cf);
const danger = Color(0xff632b21);
ThemeData foodieTheme() => ThemeData(
  fontFamily: 'Instrument Sans',
  scaffoldBackgroundColor: paper,
  colorScheme: ColorScheme.fromSeed(
    seedColor: brand,
    primary: brand,
    error: danger,
    surface: paper,
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 33,
      height: 1.15,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      height: 1.18,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      height: 1.25,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w600,
    ),
    bodyMedium: TextStyle(fontSize: 16, height: 1.28),
    bodySmall: TextStyle(fontSize: 13, height: 1.28, color: muted),
  ).apply(bodyColor: brand, displayColor: brand),
  dividerTheme: const DividerThemeData(
    color: Color(0x30203e1b),
    space: 14,
    thickness: 1,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: brand,
      foregroundColor: paper,
      minimumSize: const Size(44, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: UnderlineInputBorder(),
  ),
);
