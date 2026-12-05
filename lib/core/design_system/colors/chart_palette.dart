import 'package:flutter/material.dart';

/// Ordered chart colors; always pair color with a label, value or marker.
abstract final class NirChartPalette {
  static const light = <Color>[
    Color(0xFF315B73), Color(0xFF76558D), Color(0xFFA66B45),
    Color(0xFF4C806D), Color(0xFF9A762B), Color(0xFF65728B),
  ];
  static const dark = <Color>[
    Color(0xFF8AB7D2), Color(0xFFC1A0D5), Color(0xFFE1A67F),
    Color(0xFF91C5AE), Color(0xFFE1BF6A), Color(0xFFA9B8D0),
  ];
  static List<Color> forBrightness(Brightness b) => b == Brightness.dark ? dark : light;
}
