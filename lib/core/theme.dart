import 'package:flutter/material.dart';

/// NIR brand: deep indigo (primary) with a warm gold highlight.
const Color kAccent = Color(0xFF5B5BF0);
const Color kGold = Color(0xFFD4A017);

@immutable
class NirColors extends ThemeExtension<NirColors> {
  const NirColors({
    required this.sidebar,
    required this.surface,
    required this.secondaryText,
    required this.border,
  });

  final Color sidebar;
  final Color surface;
  final Color secondaryText;
  final Color border;

  @override
  NirColors copyWith({Color? sidebar, Color? surface, Color? secondaryText, Color? border}) =>
      NirColors(
        sidebar: sidebar ?? this.sidebar,
        surface: surface ?? this.surface,
        secondaryText: secondaryText ?? this.secondaryText,
        border: border ?? this.border,
      );

  @override
  NirColors lerp(ThemeExtension<NirColors>? other, double t) {
    if (other is! NirColors) return this;
    return NirColors(
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

class AppTheme {
  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? const Color(0xFF0E1017) : const Color(0xFFF6F7FB);
    final sidebar = dark ? const Color(0xFF0A0C12) : const Color(0xFFFFFFFF);
    final surface = dark ? const Color(0xFF181B26) : const Color(0xFFFFFFFF);
    final raised = dark ? const Color(0xFF1F2330) : const Color(0xFFEEF0F8);
    final text = dark ? const Color(0xFFEDEEF5) : const Color(0xFF14162B);
    final secondary = dark ? const Color(0xFF9AA0B8) : const Color(0xFF5E6480);
    final border = dark ? const Color(0xFF282C3C) : const Color(0xFFE3E6F1);
    final accent = dark ? const Color(0xFF8C8CFF) : kAccent;
    final onAccent = dark ? const Color(0xFF0E1017) : Colors.white;

    final scheme = ColorScheme(
      brightness: b,
      primary: accent,
      onPrimary: onAccent,
      secondary: kGold,
      onSecondary: const Color(0xFF1A1400),
      tertiary: kGold,
      error: const Color(0xFFEF4444),
      onError: Colors.white,
      surface: bg,
      onSurface: text,
      outline: border,
    );

    final base = ThemeData(brightness: b, useMaterial3: true);
    final textTheme = base.textTheme.apply(bodyColor: text, displayColor: text).copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, color: text),
          titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: text),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.55, color: text),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5, color: text),
        );

    final r14 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final menuColor = dark ? const Color(0xFF1B1F2C) : Colors.white;

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      dividerColor: border,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
      }),
      extensions: [
        NirColors(sidebar: sidebar, surface: surface, secondaryText: secondary, border: border),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(color: text, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: sidebar,
        surfaceTintColor: Colors.transparent,
        width: 300,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: menuColor,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: r14,
        backgroundColor: dark ? const Color(0xFFEDEEF5) : const Color(0xFF14162B),
        contentTextStyle: TextStyle(color: dark ? const Color(0xFF14162B) : Colors.white),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: menuColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          elevation: 0,
          shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          side: BorderSide(color: border),
          shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          shape: r14,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: text,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onAccent,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: raised,
        selectedColor: accent.withAlpha(40),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w500),
      ),
      listTileTheme: ListTileThemeData(
        shape: r14,
        iconColor: secondary,
        selectedColor: accent,
        selectedTileColor: accent.withAlpha(26),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFFEDEEF5) : const Color(0xFF14162B),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: TextStyle(color: dark ? const Color(0xFF14162B) : Colors.white, fontSize: 12),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onAccent : secondary),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? accent : raised),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: raised),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(8),
        thumbColor: WidgetStateProperty.all(secondary.withAlpha(90)),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
    );
  }
}
