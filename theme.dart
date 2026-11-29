import 'package:flutter/material.dart';

const Color kAccent = Color(0xFF10A37F);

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
    final bg = dark ? const Color(0xFF212121) : const Color(0xFFFFFFFF);
    final sidebar = dark ? const Color(0xFF171717) : const Color(0xFFF9F9F9);
    final surface = dark ? const Color(0xFF303030) : const Color(0xFFF1F1F1);
    final text = dark ? const Color(0xFFECECEC) : const Color(0xFF0D0D0D);
    final secondary = dark ? const Color(0xFFA0A0A0) : const Color(0xFF6B6B6B);
    final border = dark ? const Color(0xFF3A3A3A) : const Color(0xFFE5E5E5);
    final accent = dark ? kAccent : const Color(0xFF0E8F6F);

    final scheme = ColorScheme(
      brightness: b,
      primary: accent,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      error: const Color(0xFFEF4444),
      onError: Colors.white,
      surface: bg,
      onSurface: text,
    );

    final base = ThemeData(brightness: b, useMaterial3: true);
    final textTheme = base.textTheme.apply(bodyColor: text, displayColor: text);

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      dividerColor: border,
      textTheme: textTheme,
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
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: sidebar,
        surfaceTintColor: Colors.transparent,
        width: 300,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? const Color(0xFF2A2A2A) : Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFFECECEC) : const Color(0xFF212121),
        contentTextStyle: TextStyle(color: dark ? const Color(0xFF212121) : Colors.white),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: dark ? const Color(0xFF2A2A2A) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
    );
  }
}
