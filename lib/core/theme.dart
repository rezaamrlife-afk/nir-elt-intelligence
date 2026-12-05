import 'package:flutter/material.dart';

import 'design_system/colors/brand_palette.dart';
import 'design_system/colors/dark_palette.dart';
import 'design_system/colors/light_palette.dart';
import 'design_system/colors/module_palette.dart';
import 'design_system/colors/semantic_palette.dart';

export 'design_system/colors/brand_palette.dart';
export 'design_system/colors/chart_palette.dart';
export 'design_system/colors/module_palette.dart';
export 'design_system/colors/semantic_palette.dart';

const Color kAccent = NirBrandPalette.deepBrown;
const Color kGold = NirBrandPalette.signatureGold;

@immutable
class NirColors extends ThemeExtension<NirColors> {
  const NirColors({required this.sidebar, required this.surface, required this.secondaryText, required this.border});
  final Color sidebar, surface, secondaryText, border;

  @override
  NirColors copyWith({Color? sidebar, Color? surface, Color? secondaryText, Color? border}) => NirColors(
    sidebar: sidebar ?? this.sidebar, surface: surface ?? this.surface,
    secondaryText: secondaryText ?? this.secondaryText, border: border ?? this.border,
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

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final background = dark ? NirDarkPalette.background : NirLightPalette.background;
    final sidebar = dark ? NirDarkPalette.sidebar : NirLightPalette.sidebar;
    final surface = dark ? NirDarkPalette.surface : NirLightPalette.surface;
    final surfaceAlt = dark ? NirDarkPalette.surfaceAlt : NirLightPalette.surfaceAlt;
    final raised = dark ? NirDarkPalette.raisedSurface : NirLightPalette.raisedSurface;
    final primary = dark ? NirDarkPalette.primary : NirLightPalette.primary;
    final onPrimary = dark ? NirDarkPalette.onPrimary : NirLightPalette.onPrimary;
    final secondary = dark ? NirDarkPalette.secondary : NirLightPalette.secondary;
    final onSecondary = dark ? NirDarkPalette.onSecondary : NirLightPalette.onSecondary;
    final text = dark ? NirDarkPalette.textPrimary : NirLightPalette.textPrimary;
    final secondaryText = dark ? NirDarkPalette.textSecondary : NirLightPalette.textSecondary;
    final border = dark ? NirDarkPalette.border : NirLightPalette.border;
    final gold = dark ? NirDarkPalette.gold : NirLightPalette.gold;
    final onGold = dark ? NirDarkPalette.onGold : NirLightPalette.onGold;

    final scheme = ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
      primary: primary, onPrimary: onPrimary, primaryContainer: raised, onPrimaryContainer: text,
      secondary: secondary, onSecondary: onSecondary, tertiary: gold, onTertiary: onGold,
      surface: surface, onSurface: text, surfaceContainerLowest: background,
      surfaceContainerLow: surface, surfaceContainer: surfaceAlt,
      surfaceContainerHigh: raised, surfaceContainerHighest: raised,
      onSurfaceVariant: secondaryText, outline: border, outlineVariant: border,
      error: NirSemanticPalette.error(brightness),
      onError: dark ? NirDarkPalette.background : Colors.white,
      errorContainer: NirSemanticPalette.errorContainer(brightness),
      onErrorContainer: NirSemanticPalette.onErrorContainer(brightness),
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    final textTheme = base.textTheme.apply(bodyColor: text, displayColor: text).copyWith(
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, color: text),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: text),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.55, color: text),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5, color: text),
    );
    final r14 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final r18 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border));
    final menuColor = raised;
    final snackBackground = dark ? NirLightPalette.surface : NirDarkPalette.surface;
    final snackForeground = dark ? NirLightPalette.textPrimary : NirDarkPalette.textPrimary;

    return base.copyWith(
      colorScheme: scheme, scaffoldBackgroundColor: background, canvasColor: background,
      dividerColor: border, textTheme: textTheme, visualDensity: VisualDensity.standard,
      extensions: [NirColors(sidebar: sidebar, surface: surface, secondaryText: secondaryText, border: border)],
      cardTheme: CardThemeData(elevation: 0, color: surface, surfaceTintColor: Colors.transparent, shape: r18),
      appBarTheme: AppBarTheme(
        backgroundColor: background, foregroundColor: text, elevation: 0, scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent, centerTitle: false,
        titleTextStyle: TextStyle(color: text, fontSize: 18, fontWeight: FontWeight.w700),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: sidebar, surfaceTintColor: Colors.transparent, width: 300),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: menuColor, surfaceTintColor: Colors.transparent, showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: surfaceAlt,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: primary, width: 1.5)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating, shape: r14,
        backgroundColor: snackBackground, contentTextStyle: TextStyle(color: snackForeground),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: menuColor, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary, shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary, elevation: 0, shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(foregroundColor: text, side: BorderSide(color: border), shape: r14,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary, shape: r14, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: text, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary, foregroundColor: onPrimary, elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceAlt, selectedColor: raised, side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w500),
      ),
      listTileTheme: ListTileThemeData(shape: r14, iconColor: secondaryText, selectedColor: primary, selectedTileColor: raised),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: snackBackground, borderRadius: BorderRadius.circular(10)),
        textStyle: TextStyle(color: snackForeground, fontSize: 12),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? onPrimary : secondaryText),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? primary.withAlpha(90) : raised),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary, linearTrackColor: raised),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6), radius: const Radius.circular(8),
        thumbColor: WidgetStateProperty.all(secondaryText.withAlpha(90)),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
    );
  }

  static ThemeData forModule(ThemeData base, NirModuleId module) {
    final tokens = NirModulePalettes.of(module);
    final brightness = base.brightness;
    final accent = tokens.accentFor(brightness);
    final onAccent = tokens.onAccentFor(brightness);
    final soft = tokens.softFor(brightness);
    final strong = tokens.strongFor(brightness);
    final scheme = base.colorScheme.copyWith(
      primary: accent, onPrimary: onAccent, primaryContainer: soft, onPrimaryContainer: strong,
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return base.copyWith(
      colorScheme: scheme,
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: onAccent, shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: onAccent, elevation: 0, shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent, shape: shape, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent, foregroundColor: onAccent, elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      progressIndicatorTheme: base.progressIndicatorTheme.copyWith(color: accent),
      chipTheme: base.chipTheme.copyWith(selectedColor: soft, secondarySelectedColor: soft),
      listTileTheme: base.listTileTheme.copyWith(selectedColor: accent, selectedTileColor: soft),
      switchTheme: base.switchTheme.copyWith(
        thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? onAccent : scheme.onSurfaceVariant),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? accent.withAlpha(90) : scheme.surfaceContainerHighest),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
    );
  }
}

class ModuleTheme extends StatelessWidget {
  const ModuleTheme({super.key, required this.module, required this.child});
  final NirModuleId module;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.forModule(Theme.of(context), module),
    child: child,
  );
}
