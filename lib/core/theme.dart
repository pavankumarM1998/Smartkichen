import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/ingredients.dart';

/// Colours taken from the kitchen: a steel box, curry leaf, turmeric, chilli.
class Palette {
  final bool dark;
  final Color bg, surface, raised, line, ink, soft, leaf, onLeaf, leafTint, turmeric, chilli, chilliTint;
  final Color steelHi, steelMid, steelLo;

  /// Gold for buttons, the darker or lighter gold for words, and the bar at the
  /// top of every page.
  final Color gold, onGold, goldInk, bar, onBar;
  const Palette._({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.ink,
    required this.soft,
    required this.leaf,
    required this.onLeaf,
    required this.leafTint,
    required this.turmeric,
    required this.chilli,
    required this.chilliTint,
    required this.steelHi,
    required this.steelMid,
    required this.steelLo,
    required this.gold,
    required this.onGold,
    required this.goldInk,
    required this.bar,
    required this.onBar,
  });

  static const light = Palette._(
    dark: false,
    bg: Color(0xFFF0F4F2),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    line: Color(0xFFD5DEDA),
    ink: Color(0xFF10231C),
    soft: Color(0xFF50625B),
    leaf: Color(0xFF0A7D55),
    onLeaf: Color(0xFFFFFFFF),
    leafTint: Color(0xFFE2F2EA),
    turmeric: Color(0xFFF4B400),
    chilli: Color(0xFFB92D1C),
    chilliTint: Color(0xFFF8DDD7),
    steelHi: Color(0xFFFDFEFE),
    steelMid: Color(0xFFC9D2D2),
    steelLo: Color(0xFF93A09F),
    gold: Color(0xFFD6B25A),
    onGold: Color(0xFF2A1D05),
    goldInk: Color(0xFF8A6312),
    bar: Color(0xFF0A7D55),
    onBar: Color(0xFFFFFFFF),
  );

  static const night = Palette._(
    dark: true,
    bg: Color(0xFF0C1613),
    surface: Color(0xFF14211D),
    raised: Color(0xFF1B2B26),
    line: Color(0xFF2C3F39),
    ink: Color(0xFFEAF1EE),
    soft: Color(0xFFA0B3AB),
    leaf: Color(0xFF66C9A3),
    onLeaf: Color(0xFF06251A),
    leafTint: Color(0xFF1C3B30),
    turmeric: Color(0xFFF6C234),
    chilli: Color(0xFFFF8A73),
    chilliTint: Color(0xFF43211B),
    steelHi: Color(0xFF6D7C7A),
    steelMid: Color(0xFF3F4D4A),
    steelLo: Color(0xFF1F2A28),
    gold: Color(0xFFD9B65F),
    onGold: Color(0xFF2A1D05),
    goldInk: Color(0xFFE6C878),
    bar: Color(0xFF0F3D2E),
    onBar: Color(0xFFEAF1EE),
  );
}

extension PaletteContext on BuildContext {
  Palette get c => Theme.of(this).brightness == Brightness.dark ? Palette.night : Palette.light;
}

Color catColor(FoodCat c) => switch (c) {
  FoodCat.veg => const Color(0xFF4F8A34),
  FoodCat.fruit => const Color(0xFFE2703A),
  FoodCat.dairy => const Color(0xFFF1E7CC),
  FoodCat.grain => const Color(0xFFCB9A4A),
  FoodCat.pulse => const Color(0xFFEBBE3A),
  FoodCat.spice => const Color(0xFFA92E1C),
  FoodCat.other => const Color(0xFF6E4734),
};

IconData catIcon(FoodCat c) => switch (c) {
  FoodCat.veg => Icons.eco_outlined,
  FoodCat.fruit => Icons.local_florist_outlined,
  FoodCat.dairy => Icons.egg_alt_outlined,
  FoodCat.grain => Icons.grain,
  FoodCat.pulse => Icons.scatter_plot_outlined,
  FoodCat.spice => Icons.local_fire_department_outlined,
  FoodCat.other => Icons.restaurant_outlined,
};

(String, String) catName(FoodCat c, {bool long = false}) => switch (c) {
  FoodCat.veg => long ? ('Vegetables', 'కూరగాయలు') : ('Veg', 'కూరలు'),
  FoodCat.fruit => ('Fruit', 'పండ్లు'),
  FoodCat.dairy => long ? ('Dairy and eggs', 'పాలు, గుడ్లు') : ('Dairy', 'పాలు'),
  FoodCat.grain => long ? ('Grains and flours', 'ధాన్యాలు, పిండి') : ('Grains', 'ధాన్యం'),
  FoodCat.pulse => long ? ('Dals and beans', 'పప్పులు') : ('Dals', 'పప్పులు'),
  FoodCat.spice => long ? ('Spices and oils', 'మసాలాలు, నూనె') : ('Spices', 'మసాలా'),
  FoodCat.other => long ? ('Meat, nuts and other', 'మాంసం, గింజలు, ఇతర') : ('Other', 'ఇతర'),
};

/// One family per script; Latin and Telugu come from the main font.
const _scripts = [
  'AnekDevanagari', 'AnekTamil', 'AnekKannada',
  // In a browser the others come a little later; these have only the letters
  // of "हिन्दी", "தமிழ்" and "ಕನ್ನಡ", for choosing a language.
  if (kIsWeb) ...['NamesDevanagari', 'NamesTamil', 'NamesKannada'], //
];

/// The pages beside a side menu: that is green already, so their bars are quiet
/// and their words start at [edge].
ThemeData deskTheme(ThemeData t, double edge) {
  final c = t.brightness == Brightness.dark ? Palette.night : Palette.light;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      titleTextStyle: t.textTheme.headlineMedium,
      shape: const RoundedRectangleBorder(),
      toolbarHeight: 76,
      titleSpacing: 8,
      scrolledUnderElevation: 1,
      shadowColor: Colors.black38,
      actionsPadding: EdgeInsetsDirectional.only(end: max(0, edge - 12)),
    ),
    snackBarTheme: t.snackBarTheme.copyWith(width: 480),
  );
}

/// The lower edge of the green bar.
const barShape = RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)));

ThemeData buildTheme(Palette c) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: c.leaf,
        brightness: c.dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: c.leaf,
        onPrimary: c.onLeaf,
        primaryContainer: c.leafTint,
        onPrimaryContainer: c.ink,
        secondaryContainer: c.leafTint,
        onSecondaryContainer: c.ink,
        // AM and PM in the time picker.
        tertiaryContainer: c.leafTint,
        onTertiaryContainer: c.ink,
        surface: c.surface,
        onSurface: c.ink,
        onSurfaceVariant: c.soft,
        outline: c.line,
        outlineVariant: c.line,
        error: c.chilli,
        surfaceContainerLowest: c.raised,
        surfaceContainerLow: c.surface,
        surfaceContainer: c.surface,
        surfaceContainerHigh: c.raised,
        surfaceContainerHighest: c.raised,
      );
  // Telugu vowel signs sit above and below the line, so heights stay generous.
  TextStyle t(double size, FontWeight w, [double h = 1.35, Color? col]) =>
      TextStyle(
        fontFamily: 'Anek',
        fontFamilyFallback: _scripts,
        fontSize: size,
        fontWeight: w,
        height: h,
        color: col ?? c.ink,
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    fontFamily: 'Anek',
    fontFamilyFallback: _scripts,
    splashFactory: InkSparkle.splashFactory,
    // A new page fades in while it slides a little.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        ...const PageTransitionsTheme().builders,
        TargetPlatform.android: const FadeForwardsPageTransitionsBuilder(),
      },
    ),
    textTheme: TextTheme(
      displaySmall: t(34, FontWeight.w800, 1.15),
      headlineMedium: t(27, FontWeight.w800, 1.2),
      titleLarge: t(21, FontWeight.w700, 1.25),
      titleMedium: t(17, FontWeight.w700, 1.3),
      titleSmall: t(15, FontWeight.w600, 1.3),
      bodyLarge: t(17, FontWeight.w400, 1.45),
      bodyMedium: t(15.5, FontWeight.w400, 1.4),
      bodySmall: t(13.5, FontWeight.w500, 1.35, c.soft),
      labelLarge: t(16, FontWeight.w700, 1.2),
      labelMedium: t(13.5, FontWeight.w600, 1.2),
      labelSmall: t(12.5, FontWeight.w600, 1.2),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bar,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.onBar,
      titleTextStyle: t(21, FontWeight.w700, 1.25, c.onBar),
      centerTitle: false,
      scrolledUnderElevation: 0,
      shape: barShape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: t(16, FontWeight.w700, 1.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: const StadiumBorder(),
        side: BorderSide(color: c.line, width: 1.5),
        foregroundColor: c.leaf,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: t(16, FontWeight.w700, 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.leaf,
        minimumSize: const Size(48, 48),
        textStyle: t(15, FontWeight.w700, 1.2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface,
      selectedColor: c.leaf,
      side: BorderSide(color: c.line),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: t(14.5, FontWeight.w600, 1.2).copyWith(
        color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? c.onLeaf : c.ink),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.raised,
      hintStyle: t(15.5, FontWeight.w400, 1.3, c.soft),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.leaf, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.leafTint,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => t(
          12.5,
          s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
          1.2,
          s.contains(WidgetState.selected) ? c.ink : c.soft,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? c.leaf : c.soft, size: 25),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.surface, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.dark ? c.raised : c.ink,
      contentTextStyle: t(15, FontWeight.w500, 1.3, c.dark ? c.ink : Colors.white),
      actionTextColor: c.turmeric,
      shape: shape,
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.leaf),
  );
}
