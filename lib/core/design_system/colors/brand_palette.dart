import 'package:flutter/material.dart';

abstract final class NirBrandPalette {
  static const deepInk = Color(0xFF171410);
  static const brandBrown = Color(0xFF211D18);
  static const deepBrown = Color(0xFF2B251D);
  static const signatureGold = Color(0xFFD4AF37);
  static const champagneGold = Color(0xFFE6C65C);
  static const warmIvory = Color(0xFFF4F0E6);
  static const goldTextLight = Color(0xFF805D18);

  static Color primaryAction(Brightness b) => b == Brightness.dark ? champagneGold : deepBrown;
  static Color navigationAccent(Brightness b) => b == Brightness.dark ? champagneGold : goldTextLight;
  static Color navigationOnAccent(Brightness b) => b == Brightness.dark ? brandBrown : Colors.white;
}
