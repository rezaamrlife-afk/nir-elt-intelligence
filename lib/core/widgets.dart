import 'package:flutter/material.dart';

import '../data/modes.dart';
import 'ext.dart';
import 'design_system/colors/brand_palette.dart';
import 'design_system/colors/module_palette.dart';

/// Rounded-square tinted icon used as each mode's identity mark.
class ModeAvatar extends StatelessWidget {
  const ModeAvatar({super.key, required this.mode, this.size = 40});
  final LearningMode mode;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: NirModulePalettes.accentForModeId(mode.id, Theme.of(context).brightness, mode.color).withAlpha(38),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(mode.icon, color: NirModulePalettes.accentForModeId(mode.id, Theme.of(context).brightness, mode.color), size: size * 0.52),
    );
  }
}

/// Subtle NIR brand mark.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [NirBrandPalette.deepBrown, NirBrandPalette.deepInk],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: NirBrandPalette.signatureGold.withAlpha(90)),
        boxShadow: [BoxShadow(color: NirBrandPalette.signatureGold.withAlpha(28), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Text(
        'N',
        style: TextStyle(
          color: NirBrandPalette.champagneGold,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.55,
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 16, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: context.nir.secondaryText,
        ),
      ),
    );
  }
}

/// Keeps content readable on wide screens.
class Centered extends StatelessWidget {
  const Centered({super.key, required this.child, this.maxWidth = 760});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
