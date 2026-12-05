import 'package:flutter/material.dart';
import 'brand_palette.dart';

enum NirModuleId { nira, niron, nirvo, nirve, nirev, niras, simulation, cefr }

@immutable
class NirModulePalette {
  const NirModulePalette({
    required this.lightAccent, required this.lightStrong, required this.lightSoft,
    required this.darkAccent, required this.darkStrong, required this.darkSoft,
  });

  final Color lightAccent, lightStrong, lightSoft, darkAccent, darkStrong, darkSoft;
  Color accentFor(Brightness b) => b == Brightness.dark ? darkAccent : lightAccent;
  Color strongFor(Brightness b) => b == Brightness.dark ? darkStrong : lightStrong;
  Color softFor(Brightness b) => b == Brightness.dark ? darkSoft : lightSoft;
  Color onAccentFor(Brightness b) => b == Brightness.dark ? NirBrandPalette.deepInk : Colors.white;
}

abstract final class NirModulePalettes {
  static const niraLightAccent = Color(0xFF5147A8);
  static const nironLightAccent = Color(0xFF176B63);
  static const nirvoLightAccent = Color(0xFF285F9B);
  static const nirveLightAccent = Color(0xFF8A4052);
  static const nirevLightAccent = Color(0xFF75469A);
  static const nirasLightAccent = Color(0xFF805D18);
  static const simulationLightAccent = Color(0xFFA64F3B);
  static const cefrLightAccent = Color(0xFF526B7A);
  static const nira = NirModulePalette(
    lightAccent: niraLightAccent, lightStrong: Color(0xFF3F367F), lightSoft: Color(0xFFEEECFA),
    darkAccent: Color(0xFFB5AEFF), darkStrong: Color(0xFFD5D0FF), darkSoft: Color(0xFF302C50),
  );
  static const niron = NirModulePalette(
    lightAccent: nironLightAccent, lightStrong: Color(0xFF11564F), lightSoft: Color(0xFFE3F1EE),
    darkAccent: Color(0xFF76C9BC), darkStrong: Color(0xFFB2E9E0), darkSoft: Color(0xFF1D3B36),
  );
  static const nirvo = NirModulePalette(
    lightAccent: nirvoLightAccent, lightStrong: Color(0xFF1E4A7A), lightSoft: Color(0xFFE7F0FA),
    darkAccent: Color(0xFF8BBEF0), darkStrong: Color(0xFFC6E0FB), darkSoft: Color(0xFF1E344B),
  );
  static const nirve = NirModulePalette(
    lightAccent: nirveLightAccent, lightStrong: Color(0xFF6F3041), lightSoft: Color(0xFFF6E9ED),
    darkAccent: Color(0xFFE4A0B1), darkStrong: Color(0xFFF6CED7), darkSoft: Color(0xFF462A35),
  );
  static const nirev = NirModulePalette(
    lightAccent: nirevLightAccent, lightStrong: Color(0xFF5D367D), lightSoft: Color(0xFFF1EAF7),
    darkAccent: Color(0xFFC6A0E4), darkStrong: Color(0xFFE6CFF6), darkSoft: Color(0xFF3D2A4E),
  );
  static const niras = NirModulePalette(
    lightAccent: nirasLightAccent, lightStrong: Color(0xFF684A12), lightSoft: Color(0xFFF5EEDB),
    darkAccent: Color(0xFFE1BF6A), darkStrong: Color(0xFFF4DDA0), darkSoft: Color(0xFF453A25),
  );
  static const simulation = NirModulePalette(
    lightAccent: simulationLightAccent, lightStrong: Color(0xFF873D2E), lightSoft: Color(0xFFF8ECE8),
    darkAccent: Color(0xFFE49A84), darkStrong: Color(0xFFF6C6B7), darkSoft: Color(0xFF472D29),
  );
  static const cefr = NirModulePalette(
    lightAccent: cefrLightAccent, lightStrong: Color(0xFF3E5664), lightSoft: Color(0xFFEAF0F3),
    darkAccent: Color(0xFFA0BDCC), darkStrong: Color(0xFFD3E4EB), darkSoft: Color(0xFF2B3940),
  );
  static const List<NirModulePalette> all = [nira, niron, nirvo, nirve, nirev, niras, simulation, cefr];

  static NirModulePalette of(NirModuleId id) => switch (id) {
    NirModuleId.nira => nira, NirModuleId.niron => niron, NirModuleId.nirvo => nirvo,
    NirModuleId.nirve => nirve, NirModuleId.nirev => nirev, NirModuleId.niras => niras,
    NirModuleId.simulation => simulation, NirModuleId.cefr => cefr,
  };

  static NirModulePalette? forModeId(String id) => switch (id) {
    'nira' => nira, 'niron' => niron, 'nirvo' => nirvo, 'nirve' => nirve,
    'nirev' => nirev, 'niras' => niras, 'sim' => simulation, 'cefr' => cefr,
    _ => null,
  };

  static Color accentForModeId(String id, Brightness brightness, Color fallback) {
    if (id == 'general') return NirBrandPalette.primaryAction(brightness);
    return forModeId(id)?.accentFor(brightness) ?? fallback;
  }
}
