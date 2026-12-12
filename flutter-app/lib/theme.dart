// AvilonX look, the same as the website (assets/css/neo.css): Neo-Brutalism racing
// style. Solid blue and orange, black outlines, hard offset shadows (no blur),
// heavy italic headings and the Plus Jakarta Sans font.
import 'package:material_ui/material_ui.dart';

class AvColors {
  static const blue = Color(0xFF0045FF);
  static const blueDeep = Color(0xFF0033BF);
  /// The website's sky blue (info boxes, table heads).
  static const blueLight = Color(0xFFDCEAFF);
  static const blueLine = Color(0xFF111111);
  static const ground = Color(0xFFFAFAFA);
  static const ink = Color(0xFF111111);
  static const navy = Color(0xFF080F29);
  static const muted = Color(0xFF3D4660);
  static const line = Color(0xFFE3E7EF);
  static const orange = Color(0xFFFF7900);
  static const orangeDeep = Color(0xFFF06C00);
  static const gold = Color(0xFFFFC21A);
  static const silver = Color(0xFFC9D2E0);
  static const bronze = Color(0xFFE08A4B);
  static const ok = Color(0xFF0F7A36);
  static const okBg = Color(0xFFB9F5CF);
  static const warn = Color(0xFF6B4A00);
  static const warnBg = Color(0xFFFFE08A);
  static const bad = Color(0xFFC8102E);
  static const badBg = Color(0xFFFFC2CB);
}

const fontFamily = 'PlusJakartaSans';

/// Solid header blue (the stripes are drawn by RacingStripes in widgets/common.dart).
const headerGradient = LinearGradient(colors: [AvColors.blue, AvColors.blue]);
const orangeGradient = LinearGradient(colors: [AvColors.orange, AvColors.orange]);

/// A black outline with a hard offset shadow, like the website's cards and buttons
/// (border: 2px solid; box-shadow: 4px 4px 0). The shadow is drawn only where it
/// shows (outside the shape), so it works on any Material: cards, buttons, dialogs.
class NeoBorder extends RoundedRectangleBorder {
  const NeoBorder({super.borderRadius = const BorderRadius.all(Radius.circular(16)), super.side = const BorderSide(color: AvColors.ink, width: 2), this.shadow = 4});
  final double shadow;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (shadow > 0) {
      final outer = getOuterPath(rect, textDirection: textDirection);
      canvas.drawPath(Path.combine(PathOperation.difference, outer.shift(Offset(shadow, shadow)), outer), Paint()..color = AvColors.ink);
    }
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  NeoBorder copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius, double? shadow}) =>
      NeoBorder(side: side ?? this.side, borderRadius: borderRadius ?? this.borderRadius, shadow: shadow ?? this.shadow);

  @override
  NeoBorder scale(double t) => NeoBorder(side: side.scale(t), borderRadius: borderRadius * t, shadow: shadow * t);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is NeoBorder ? _lerp(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is NeoBorder ? _lerp(this, b, t) : super.lerpTo(b, t);

  static NeoBorder _lerp(NeoBorder a, NeoBorder b, double t) => NeoBorder(
        side: BorderSide.lerp(a.side, b.side, t),
        borderRadius: BorderRadiusGeometry.lerp(a.borderRadius, b.borderRadius, t)!,
        shadow: a.shadow + (b.shadow - a.shadow) * t,
      );

  @override
  bool operator ==(Object other) => other is NeoBorder && other.side == side && other.borderRadius == borderRadius && other.shadow == shadow;

  @override
  int get hashCode => Object.hash(side, borderRadius, shadow);
}

/// A white (or coloured) box with the black outline and hard shadow.
BoxDecoration neoBox({Color color = Colors.white, double radius = 16, double shadow = 4, double width = 2}) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AvColors.ink, width: width),
      boxShadow: shadow > 0 ? [BoxShadow(color: AvColors.ink, offset: Offset(shadow, shadow))] : null,
    );

/// Pressed buttons lose their shadow (they "press into" the page).
WidgetStateProperty<OutlinedBorder> _neoShape(double radius, double shadow) =>
    WidgetStateProperty.resolveWith((s) => NeoBorder(borderRadius: BorderRadius.circular(radius), shadow: s.contains(WidgetState.pressed) || s.contains(WidgetState.disabled) ? 0 : shadow));

ThemeData avilonxTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AvColors.blue, primary: AvColors.blue, secondary: AvColors.orange, surface: Colors.white, onSurface: AvColors.ink);
  OutlineInputBorder border(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: 2));
  const ink = TextStyle(color: AvColors.ink);
  ButtonStyle neoButton(Color bg, Color fg, {double shadow = 4}) => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? bg.withValues(alpha: .55) : bg),
        foregroundColor: WidgetStatePropertyAll(fg),
        overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: .08)),
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: const WidgetStatePropertyAll(Size(48, 50)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18)),
        shape: _neoShape(12, shadow),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800, fontSize: 15)),
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AvColors.ground,
    fontFamily: fontFamily,
    textTheme: TextTheme(
      headlineSmall: ink.copyWith(fontWeight: FontWeight.w800, fontStyle: FontStyle.italic),
      titleLarge: ink.copyWith(fontWeight: FontWeight.w800),
      titleMedium: ink.copyWith(fontWeight: FontWeight.w800),
      titleSmall: ink.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: ink.copyWith(fontWeight: FontWeight.w500),
      bodyMedium: ink.copyWith(fontWeight: FontWeight.w500),
      bodySmall: const TextStyle(color: AvColors.muted, fontWeight: FontWeight.w500),
      labelLarge: ink.copyWith(fontWeight: FontWeight.w800),
    ),
    cardTheme: const CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero, shape: NeoBorder()),
    dividerTheme: const DividerThemeData(color: AvColors.line, thickness: 1.5),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(color: AvColors.ink, fontWeight: FontWeight.w700),
      floatingLabelStyle: const TextStyle(color: AvColors.ink, fontWeight: FontWeight.w800),
      hintStyle: const TextStyle(color: Color(0xFF5B6478), fontWeight: FontWeight.w500),
      border: border(AvColors.ink),
      enabledBorder: border(AvColors.ink),
      disabledBorder: border(const Color(0xFF9AA3B5)),
      focusedBorder: border(AvColors.blue),
      errorBorder: border(AvColors.bad),
      focusedErrorBorder: border(AvColors.bad),
    ),
    filledButtonTheme: FilledButtonThemeData(style: neoButton(AvColors.orange, Colors.white)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: neoButton(AvColors.blue, Colors.white)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: neoButton(Colors.white, AvColors.ink, shadow: 2)),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AvColors.blue, textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800))),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AvColors.ink)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AvColors.orange,
      foregroundColor: Colors.white,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: NeoBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      shape: NeoBorder(borderRadius: BorderRadius.all(Radius.circular(20)), side: BorderSide(color: AvColors.ink, width: 3), shadow: 8),
      titleTextStyle: TextStyle(fontFamily: fontFamily, color: AvColors.ink, fontSize: 21, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)), side: BorderSide(color: AvColors.ink, width: 3)),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AvColors.ink,
      contentTextStyle: TextStyle(fontFamily: fontFamily, color: Colors.white, fontWeight: FontWeight.w700),
      shape: NeoBorder(borderRadius: BorderRadius.all(Radius.circular(12)), side: BorderSide(color: AvColors.ink, width: 2), shadow: 0),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AvColors.blue : Colors.white),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AvColors.ink),
        iconColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AvColors.ink),
        side: const WidgetStatePropertyAll(BorderSide(color: AvColors.ink, width: 2)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800)),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AvColors.blueLight,
      side: BorderSide(color: AvColors.ink, width: 2),
      shape: StadiumBorder(side: BorderSide(color: AvColors.ink, width: 2)),
      labelStyle: TextStyle(fontFamily: fontFamily, color: AvColors.ink, fontWeight: FontWeight.w800),
      checkmarkColor: AvColors.blue,
    ),
    checkboxTheme: CheckboxThemeData(side: const BorderSide(color: AvColors.ink, width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AvColors.orange, circularTrackColor: AvColors.blueLight),
    listTileTheme: const ListTileThemeData(iconColor: AvColors.ink, titleTextStyle: TextStyle(fontFamily: fontFamily, color: AvColors.ink, fontWeight: FontWeight.w700, fontSize: 16)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      height: 66,
      indicatorColor: AvColors.blue,
      indicatorShape: const NeoBorder(borderRadius: BorderRadius.all(Radius.circular(12)), shadow: 2),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => const TextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: FontWeight.w800, color: AvColors.ink)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? Colors.white : AvColors.ink)),
    ),
  );
}
