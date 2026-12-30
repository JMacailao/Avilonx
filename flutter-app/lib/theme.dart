// AvilonX look, following Apple's Human Interface Guidelines
// (developer.apple.com/design/human-interface-guidelines):
// - Color: one key colour (the AvilonX blue) for everything people can tap,
//   Apple's grouped backgrounds, label and separator colours, and status colours
//   at Apple's accessible contrast (at least 4.5:1 for text).
// - Typography: Apple's text styles (Large Title 34, Title 28/22/20, Headline 17,
//   Body 17, Callout 16, Subheadline 15, Footnote 13, Caption 12/11); regular,
//   semibold and bold only. The phone's text size setting is always respected.
// - Layout: 16 pt side margins, inset grouped cards, controls at least 44 pt.
// - Components: tab bar, navigation bar with a centred title and a back chevron,
//   filled / tinted buttons, iOS-style switches, sheets and alerts, and the
//   swipe-from-the-edge page transition.
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

class AvColors {
  // Key colour (tint) and its tinted fill.
  static const blue = Color(0xFF0A5BD3);
  static const blueDeep = Color(0xFF0A4BB0);
  static const blueLight = Color(0xFFE6EEFB);
  static const blueLine = Color(0xFFCFDDF5);
  // Apple system backgrounds and labels (light appearance).
  static const ground = Color(0xFFF2F2F7); // systemGroupedBackground
  static const paper = Color(0xFFFFFFFF); // secondarySystemGroupedBackground
  static const chrome = Color(0xFFF9F9F9); // bar background
  static const ink = Color(0xFF000000); // label
  static const muted = Color(0xFF6C6C70); // secondaryLabel, raised to 4.5:1 on the grouped background
  static const tertiary = Color(0xFF8E8E93); // systemGray, icons and hints only
  static const fill = Color(0x1F767680); // tertiarySystemFill: text fields, segmented control
  static const line = Color(0xFFC6C6C8); // opaque separator
  static const navy = Color(0xFF1C1C1E); // dark surfaces
  // Brand accent, kept for the scanner frame and highlights.
  static const orange = Color(0xFFFF8A00);
  static const orangeDeep = Color(0xFFC94F00);
  // Podium colours for rank badges.
  static const gold = Color(0xFFFFCC00);
  static const silver = Color(0xFFD1D1D6);
  static const bronze = Color(0xFFE3A66F);
  // Status colours at accessible contrast.
  static const ok = Color(0xFF248A3D);
  static const okBg = Color(0xFFE5F4E9);
  static const warn = Color(0xFF8A5200);
  static const warnBg = Color(0xFFFFF4DC);
  static const bad = Color(0xFFD70015);
  static const badBg = Color(0xFFFDE8EA);
  // iOS switch "on" colour.
  static const switchOn = Color(0xFF34C759);
}

/// The app uses the phone's system font, as Apple recommends for interface text.
/// (Kept as a constant so existing `fontFamily: fontFamily` styles still compile.)
const String? fontFamily = null;

/// A rounded shape in Apple's style: no outline, no shadow. The name and the
/// `shadow` argument are kept from the earlier racing style so callers still
/// compile; the shadow is no longer drawn.
class NeoBorder extends RoundedRectangleBorder {
  const NeoBorder({super.borderRadius = const BorderRadius.all(Radius.circular(AvRadius.card)), this.shadow = 0});
  final double shadow;
}

/// A white (or coloured) rounded box: an inset grouped surface with no outline
/// or shadow. The extra arguments are kept from the earlier racing style.
BoxDecoration neoBox({Color color = AvColors.paper, double radius = AvRadius.card, double shadow = 0, double width = 0}) =>
    BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius));

/// Apple's corner radii.
class AvRadius {
  static const card = 12.0; // inset grouped section
  static const control = 12.0; // large buttons
  static const field = 10.0; // text fields
  static const sheet = 14.0; // alerts and sheet tops
}

ThemeData avilonxTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AvColors.blue,
    primary: AvColors.blue,
    onPrimary: Colors.white,
    secondary: AvColors.blue,
    surface: AvColors.paper,
    onSurface: AvColors.ink,
    onSurfaceVariant: AvColors.muted,
    surfaceTint: Colors.transparent,
    outline: AvColors.line,
    outlineVariant: AvColors.line,
    error: AvColors.bad,
  );
  OutlineInputBorder border(Color c, [double w = 0]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AvRadius.field),
        borderSide: w == 0 ? BorderSide.none : BorderSide(color: c, width: w),
      );
  final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AvRadius.control));
  const buttonText = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AvColors.ground,
    canvasColor: AvColors.ground,
    // No ink ripples: Apple controls dim or highlight when pressed.
    splashFactory: NoSplash.splashFactory,
    highlightColor: const Color(0x14000000),
    hoverColor: const Color(0x0A000000),
    // Apple's text styles.
    textTheme: const TextTheme(
      displaySmall: TextStyle(fontSize: 34, height: 41 / 34, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: AvColors.ink), // Large Title
      headlineMedium: TextStyle(fontSize: 28, height: 34 / 28, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: AvColors.ink), // Title 1
      headlineSmall: TextStyle(fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: AvColors.ink), // Title 2
      titleLarge: TextStyle(fontSize: 20, height: 25 / 20, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: AvColors.ink), // Title 3
      titleMedium: TextStyle(fontSize: 17, height: 22 / 17, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: AvColors.ink), // Headline
      titleSmall: TextStyle(fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: AvColors.ink), // Subheadline, emphasised
      bodyLarge: TextStyle(fontSize: 17, height: 22 / 17, fontWeight: FontWeight.w400, letterSpacing: -0.4, color: AvColors.ink), // Body
      bodyMedium: TextStyle(fontSize: 16, height: 21 / 16, fontWeight: FontWeight.w400, letterSpacing: -0.3, color: AvColors.ink), // Callout
      bodySmall: TextStyle(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, letterSpacing: -0.1, color: AvColors.muted), // Footnote
      labelLarge: TextStyle(fontSize: 17, height: 22 / 17, fontWeight: FontWeight.w600, letterSpacing: -0.4), // buttons
      labelMedium: TextStyle(fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w400, color: AvColors.muted), // Caption 1
      labelSmall: TextStyle(fontSize: 11, height: 13 / 11, fontWeight: FontWeight.w500, letterSpacing: 0.1, color: AvColors.muted), // Caption 2
    ),
    // Swipe-from-the-edge page transitions on every platform.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    }),
    // Navigation bar: chrome colour, hairline, centred 17 pt semibold title, tinted buttons.
    appBarTheme: const AppBarTheme(
      backgroundColor: AvColors.chrome,
      foregroundColor: AvColors.blue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      shape: Border(bottom: BorderSide(color: AvColors.line, width: 0.5)),
      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: AvColors.ink),
      iconTheme: IconThemeData(color: AvColors.blue),
      actionsIconTheme: IconThemeData(color: AvColors.blue),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Icon(Icons.arrow_back_ios_new, size: 22),
      closeButtonIconBuilder: (context) => const Icon(Icons.close, size: 22),
    ),
    // Inset grouped sections: white on the grouped background, no shadow or border.
    cardTheme: CardThemeData(
      color: AvColors.paper,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AvRadius.card)),
    ),
    dividerTheme: const DividerThemeData(color: AvColors.line, thickness: 0.5, space: 1),
    listTileTheme: const ListTileThemeData(
      iconColor: AvColors.blue,
      textColor: AvColors.ink,
      minTileHeight: 44,
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
      titleTextStyle: TextStyle(fontSize: 17, height: 22 / 17, letterSpacing: -0.4, color: AvColors.ink),
      subtitleTextStyle: TextStyle(fontSize: 15, height: 20 / 15, letterSpacing: -0.2, color: AvColors.muted),
    ),
    // Text fields: grey fill, no outline; a tint ring when focused so the focus is visible.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AvColors.fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      labelStyle: const TextStyle(color: AvColors.muted),
      floatingLabelStyle: const TextStyle(color: AvColors.blue),
      hintStyle: const TextStyle(color: AvColors.tertiary),
      helperStyle: const TextStyle(color: AvColors.muted, fontSize: 13),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      disabledBorder: border(Colors.transparent),
      focusedBorder: border(AvColors.blue, 2),
      errorBorder: border(AvColors.bad, 1),
      focusedErrorBorder: border(AvColors.bad, 2),
    ),
    // Filled button (prominent): tint, 50 pt tall, 12 pt corners.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AvColors.blue,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AvColors.fill,
        disabledForegroundColor: AvColors.tertiary,
        minimumSize: const Size(44, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: controlShape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AvColors.blue,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 50),
        shape: controlShape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    // Outlined buttons become Apple's tinted (bordered) button: tinted fill, no outline.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AvColors.blue,
        backgroundColor: AvColors.blueLight,
        disabledForegroundColor: AvColors.tertiary,
        minimumSize: const Size(44, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        side: BorderSide.none,
        shape: controlShape,
        textStyle: buttonText,
      ),
    ),
    // Plain buttons: tint text, regular weight, at least 44 pt.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AvColors.blue,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w400, letterSpacing: -0.4),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AvColors.blue, minimumSize: const Size(44, 44))),
    // Segmented control: grey track, white selected segment, no check mark.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AvColors.paper : AvColors.fill),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? AvColors.tertiary : AvColors.ink),
        iconColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AvColors.blue : AvColors.muted),
        side: const WidgetStatePropertyAll(BorderSide(color: Color(0x14000000), width: 0.5)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
        minimumSize: const WidgetStatePropertyAll(Size(44, 40)),
        textStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(fontSize: 15, letterSpacing: -0.2, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400)),
      ),
      selectedIcon: const SizedBox.shrink(),
    ),
    // iOS-style switch: green when on, grey track when off, white thumb.
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) {
        if (s.contains(WidgetState.disabled)) return s.contains(WidgetState.selected) ? AvColors.switchOn.withValues(alpha: .4) : AvColors.fill;
        return s.contains(WidgetState.selected) ? AvColors.switchOn : const Color(0xFFE9E9EA);
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AvColors.blue : Colors.transparent),
      shape: const CircleBorder(),
      side: const BorderSide(color: AvColors.tertiary, width: 1.5),
    ),
    radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(AvColors.blue)),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AvColors.tertiary, linearTrackColor: AvColors.fill, circularTrackColor: Colors.transparent),
    // Alerts: 14 pt corners.
    dialogTheme: DialogThemeData(
      backgroundColor: AvColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AvRadius.sheet)),
      titleTextStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.4, color: AvColors.ink),
      contentTextStyle: const TextStyle(fontSize: 15, height: 20 / 15, letterSpacing: -0.2, color: AvColors.ink),
    ),
    // Sheets: grouped background, rounded top, grabber.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AvColors.ground,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0xFFC7C7CC),
      dragHandleSize: Size(36, 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AvRadius.sheet))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xF21C1C1E),
      contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AvRadius.card)),
      elevation: 0,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AvColors.fill,
      selectedColor: AvColors.blueLight,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: const TextStyle(fontSize: 15, color: AvColors.ink),
    ),
    tooltipTheme: TooltipThemeData(decoration: BoxDecoration(color: const Color(0xF21C1C1E), borderRadius: BorderRadius.circular(8))),
    // Tab bar: chrome colour, no selection pill, tint for the current tab, 11 pt labels
    // (unselected tabs in the 4.5:1 secondary label colour).
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AvColors.chrome,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 58,
      indicatorColor: Colors.transparent,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      labelPadding: const EdgeInsets.only(top: 2),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: s.contains(WidgetState.selected) ? AvColors.blue : AvColors.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 26, color: s.contains(WidgetState.selected) ? AvColors.blue : AvColors.muted)),
    ),
  );
}
