// AvilonX look, the same as the website (assets/css/neo.css): electric blue, race
// orange, black outlines, hard offset shadows, Plus Jakarta Sans, a striped blue
// header with a chequered-flag edge.
import 'package:material_ui/material_ui.dart';

class AvColors {
  static const blue = Color(0xFF0045FF);
  static const blueDeep = Color(0xFF0033BF);
  static const blueLight = Color(0xFFDCEAFF);
  static const blueLine = Color(0xFF111111);
  static const navy = Color(0xFF080F29);
  static const ground = Color(0xFFFAFAFA);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF3D4660);
  static const line = Color(0xFFE1E5EE); // thin dividers inside cards and lists
  static const outline = Color(
    0xFF111111,
  ); // the black outline of cards, fields and buttons
  static const orange = Color(0xFFFF7900);
  static const orangeDeep = Color(0xFFF06C00);
  static const gold = Color(0xFFFFC21A);
  static const ok = Color(0xFF0F7A36);
  static const okBg = Color(0xFFDCF7E6);
  static const warn = Color(0xFF8A5A00);
  static const warnBg = Color(0xFFFFF3C4);
  static const bad = Color(0xFFC8102E);
  static const badBg = Color(0xFFFFE3E7);
}

const avFont = 'PlusJakartaSans';

/// The black outline and hard shadow of the website's cards and buttons.
const neoBorder = BorderSide(color: AvColors.outline, width: 2);
List<BoxShadow> neoShadow([double d = 4]) => [
  BoxShadow(color: AvColors.ink, offset: Offset(d, d)),
];
BoxDecoration neoBox({
  Color color = Colors.white,
  double radius = 16,
  double shadow = 4,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.fromBorderSide(neoBorder),
  boxShadow: shadow > 0 ? neoShadow(shadow) : null,
);

/// Kept for older screens: the header is now solid blue with stripes (see AvHeader).
const headerGradient = LinearGradient(colors: [AvColors.blue, AvColors.blue]);
const orangeGradient = LinearGradient(
  colors: [AvColors.orange, AvColors.orange],
);

ThemeData avilonxTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AvColors.blue,
    primary: AvColors.blue,
    secondary: AvColors.orange,
    surface: Colors.white,
    error: AvColors.bad,
  );
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c, width: 2),
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
    side: neoBorder,
  );
  const buttonText = TextStyle(
    fontFamily: avFont,
    fontWeight: FontWeight.w800,
    fontSize: 15,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: avFont,
    scaffoldBackgroundColor: AvColors.ground,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontWeight: FontWeight.w800,
        fontStyle: FontStyle.italic,
        color: AvColors.ink,
        letterSpacing: -0.4,
      ),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, color: AvColors.ink),
      titleMedium: TextStyle(fontWeight: FontWeight.w800, color: AvColors.ink),
      titleSmall: TextStyle(fontWeight: FontWeight.w700, color: AvColors.ink),
      bodyLarge: TextStyle(fontWeight: FontWeight.w500, color: AvColors.ink),
      bodyMedium: TextStyle(fontWeight: FontWeight.w500, color: AvColors.ink),
      bodySmall: TextStyle(fontWeight: FontWeight.w500, color: AvColors.muted),
      labelLarge: TextStyle(fontWeight: FontWeight.w800),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: neoBorder,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AvColors.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w700,
        color: AvColors.muted,
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w800,
        color: AvColors.blue,
      ),
      hintStyle: const TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w500,
        color: Color(0xFF6B7385),
      ),
      border: border(AvColors.outline),
      enabledBorder: border(AvColors.outline),
      focusedBorder: border(AvColors.blue),
      errorBorder: border(AvColors.bad),
      focusedErrorBorder: border(AvColors.bad),
      disabledBorder: border(const Color(0xFF9AA3B5)),
    ),
    dropdownMenuTheme: const DropdownMenuThemeData(
      textStyle: TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w600,
        color: AvColors.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AvColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 50),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AvColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(48, 50),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AvColors.ink,
        backgroundColor: Colors.white,
        minimumSize: const Size(48, 50),
        side: neoBorder,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AvColors.blue,
        textStyle: buttonText,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AvColors.blueLight,
      side: neoBorder,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: const TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w700,
        color: AvColors.ink,
      ),
      checkmarkColor: AvColors.blue,
    ),
    checkboxTheme: CheckboxThemeData(
      side: neoBorder,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AvColors.blue : Colors.white,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? AvColors.blue
            : const Color(0xFFCBD2DE),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(AvColors.outline),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AvColors.blue,
      unselectedLabelColor: AvColors.muted,
      indicatorColor: AvColors.blue,
      labelStyle: TextStyle(fontFamily: avFont, fontWeight: FontWeight.w800),
      unselectedLabelStyle: TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: neoBorder,
      ),
      titleTextStyle: const TextStyle(
        fontFamily: avFont,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: AvColors.ink,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        side: neoBorder,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AvColors.navy,
      contentTextStyle: const TextStyle(
        fontFamily: avFont,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: neoBorder,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AvColors.orange,
      foregroundColor: Colors.white,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: neoBorder),
      extendedTextStyle: const TextStyle(fontFamily: avFont, fontWeight: FontWeight.w800, fontSize: 15),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AvColors.blue,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AvColors.blue,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: neoBorder,
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: avFont,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? AvColors.blue
              : AvColors.ink,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? Colors.white : AvColors.ink,
        ),
      ),
    ),
  );
}
