import 'package:flutter/material.dart';

class DesignTokens {
  // Core palette
  static const Color christmasRed = Color(0xFFE53935);
  static const Color berry = Color(0xFFC62828);
  static const Color deepCrimson = Color(0xFF4A0E17);
  static const Color evergreen = Color(0xFF1B5E45);
  static const Color pine = Color(0xFF0F3D2E);
  static const Color mint = Color(0xFF69F0AE);
  static const Color ice = Color(0xFF8FD3FF);
  static const Color aurora = Color(0xFF64FFDA);
  static const Color nightSkyTop = Color(0xFF050B18);
  static const Color nightSkyBottom = Color(0xFF13293D);
  static const Color warmGold = Color(0xFFFFD54F);
  static const Color amber = Color(0xFFFFA000);
  static const Color creamText = Color(0xFFFFF8E7);
  static const Color mutedText = Color(0xB3FFF8E7);
  static const Color frostedSurface = Color(0x24FFFFFF);
  static const Color frostedBorder = Color(0x40FFFFFF);

  // Type
  static const String displayFont = 'MountainsOfChristmas';
  static const String bodyFont = 'Quicksand';

  // Gradients
  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF4C2), Color(0xFFFFD54F), Color(0xFFFFA000)],
  );
  static const LinearGradient redGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6B6B), Color(0xFFE53935), Color(0xFF8E1A1A)],
  );
  static const LinearGradient greenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4CD08A), Color(0xFF1B8A5A), Color(0xFF0F3D2E)],
  );
  static const LinearGradient iceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB3E5FC), Color(0xFF4FC3F7), Color(0xFF1565C0)],
  );
  static const LinearGradient auroraGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF64FFDA), Color(0xFF7C4DFF), Color(0xFFFF4081)],
  );

  /// Display text in the festive script, with an optional glow.
  static TextStyle display(double size, {Color color = creamText, bool glow = true}) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.1,
      shadows: glow
          ? [
              Shadow(color: warmGold.withValues(alpha: 0.55), blurRadius: 18),
              const Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
            ]
          : null,
    );
  }
}
