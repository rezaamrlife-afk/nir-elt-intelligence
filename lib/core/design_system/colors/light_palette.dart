import 'package:flutter/material.dart';
import 'brand_palette.dart';

abstract final class NirLightPalette {
  static const background = Color(0xFFF7F5EF);
  static const sidebar = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF0EEE7);
  static const raisedSurface = Color(0xFFEAE5D9);
  static const primary = NirBrandPalette.deepBrown;
  static const onPrimary = NirBrandPalette.warmIvory;
  static const secondary = NirBrandPalette.goldTextLight;
  static const onSecondary = Colors.white;
  static const textPrimary = NirBrandPalette.brandBrown;
  static const textSecondary = Color(0xFF625D53);
  static const border = Color(0xFFDED8CA);
  static const gold = NirBrandPalette.signatureGold;
  static const onGold = NirBrandPalette.brandBrown;
}
