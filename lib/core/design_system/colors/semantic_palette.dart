import 'package:flutter/material.dart';

abstract final class NirSemanticPalette {
  static const successLight = Color(0xFF16845B);
  static const successDark = Color(0xFF4BC995);
  static const warningLight = Color(0xFFA66B16);
  static const warningDark = Color(0xFFE7B65B);
  static const errorLight = Color(0xFFB93D45);
  static const errorDark = Color(0xFFF07878);
  static const infoLight = Color(0xFF2877B8);
  static const infoDark = Color(0xFF71B5F0);
  static const errorContainerLight = Color(0xFFF6E5E5);
  static const errorContainerDark = Color(0xFF46262A);
  static const onErrorContainerLight = Color(0xFF7E2229);
  static const onErrorContainerDark = Color(0xFFFFD8DA);

  static Color success(Brightness b) => b == Brightness.dark ? successDark : successLight;
  static Color warning(Brightness b) => b == Brightness.dark ? warningDark : warningLight;
  static Color error(Brightness b) => b == Brightness.dark ? errorDark : errorLight;
  static Color info(Brightness b) => b == Brightness.dark ? infoDark : infoLight;
  static Color errorContainer(Brightness b) => b == Brightness.dark ? errorContainerDark : errorContainerLight;
  static Color onErrorContainer(Brightness b) => b == Brightness.dark ? onErrorContainerDark : onErrorContainerLight;
}
