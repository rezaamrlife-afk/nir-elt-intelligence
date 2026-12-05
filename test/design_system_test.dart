import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nir_academy_ai/core/design_system/colors/brand_palette.dart';
import 'package:nir_academy_ai/core/design_system/colors/dark_palette.dart';
import 'package:nir_academy_ai/core/design_system/colors/light_palette.dart';
import 'package:nir_academy_ai/core/design_system/colors/module_palette.dart';
import 'package:nir_academy_ai/core/theme.dart';

double _luminance(Color color) {
  double channel(int value) {
    final v = value / 255;
    return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }
  return 0.2126 * channel(color.red) + 0.7152 * channel(color.green) + 0.0722 * channel(color.blue);
}
double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  group('NIR Intelligence color system', () {
    test('global light and dark surfaces use approved brand tokens', () {
      expect(AppTheme.light().scaffoldBackgroundColor, NirLightPalette.background);
      expect(AppTheme.dark().scaffoldBackgroundColor, NirDarkPalette.background);
      expect(NirLightPalette.primary, NirBrandPalette.deepBrown);
      expect(NirDarkPalette.primary, NirBrandPalette.champagneGold);
    });
    test('module accent and soft pairs meet WCAG AA text contrast', () {
      for (final p in NirModulePalettes.all) {
        expect(_contrast(p.lightAccent, Colors.white), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.darkAccent, NirBrandPalette.deepInk), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.lightStrong, p.lightSoft), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.darkStrong, p.darkSoft), greaterThanOrEqualTo(4.5));
      }
    });
    test('module theme changes accent without changing global surfaces', () {
      final base = AppTheme.light();
      final module = AppTheme.forModule(base, NirModuleId.niron);
      expect(module.colorScheme.primary, NirModulePalettes.niron.lightAccent);
      expect(module.scaffoldBackgroundColor, base.scaffoldBackgroundColor);
      expect(module.colorScheme.surface, base.colorScheme.surface);
    });
    test('chat mode IDs resolve to matching identities', () {
      expect(NirModulePalettes.forModeId('nira'), NirModulePalettes.nira);
      expect(NirModulePalettes.forModeId('sim'), NirModulePalettes.simulation);
      expect(NirModulePalettes.forModeId('cefr'), NirModulePalettes.cefr);
      expect(NirModulePalettes.accentForModeId('general', Brightness.dark, Colors.black), NirBrandPalette.champagneGold);
      expect(NirModulePalettes.forModeId('unknown'), isNull);
    });
  });
}
