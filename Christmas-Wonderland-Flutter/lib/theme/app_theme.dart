import 'package:flutter/material.dart';
import 'design_tokens.dart';

class AppTheme {
  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: DesignTokens.christmasRed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: DesignTokens.warmGold,
      onPrimary: Colors.black,
      secondary: DesignTokens.mint,
      surface: const Color(0xFF0E1A2E),
    );

    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: DesignTokens.bodyFont,
      brightness: Brightness.dark,
    );

    return base.copyWith(
      // Every route is see-through: the 3D wonderland lives behind the Navigator.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      textTheme: base.textTheme.apply(
        fontFamily: DesignTokens.bodyFont,
        bodyColor: DesignTokens.creamText,
        displayColor: DesignTokens.creamText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: DesignTokens.creamText,
        titleTextStyle: TextStyle(
          fontFamily: DesignTokens.displayFont,
          fontWeight: FontWeight.w700,
          fontSize: 28,
          color: DesignTokens.creamText,
          shadows: [Shadow(color: Color(0x88FFD54F), blurRadius: 14)],
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeScaleTransitionsBuilder(),
          TargetPlatform.iOS: _FadeScaleTransitionsBuilder(),
          TargetPlatform.windows: _FadeScaleTransitionsBuilder(),
          TargetPlatform.macOS: _FadeScaleTransitionsBuilder(),
          TargetPlatform.linux: _FadeScaleTransitionsBuilder(),
          TargetPlatform.fuchsia: _FadeScaleTransitionsBuilder(),
        },
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xF2101D33),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: DesignTokens.warmGold.withValues(alpha: 0.4)),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: DesignTokens.displayFont,
          fontWeight: FontWeight.w700,
          fontSize: 28,
          color: DesignTokens.creamText,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: DesignTokens.bodyFont,
          fontSize: 15,
          color: DesignTokens.creamText,
          height: 1.4,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xF0142542),
        contentTextStyle: const TextStyle(
          fontFamily: DesignTokens.bodyFont,
          fontWeight: FontWeight.w600,
          color: DesignTokens.creamText,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: DesignTokens.warmGold.withValues(alpha: 0.4)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.08),
        selectedColor: DesignTokens.warmGold,
        labelStyle: const TextStyle(
          fontFamily: DesignTokens.bodyFont,
          fontWeight: FontWeight.w600,
          color: DesignTokens.creamText,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: DesignTokens.bodyFont,
          fontWeight: FontWeight.w700,
          color: Colors.black,
        ),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        shape: const StadiumBorder(),
        checkmarkColor: Colors.black,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.07),
        hintStyle: const TextStyle(color: Colors.white54),
        labelStyle: const TextStyle(color: Colors.white70),
        floatingLabelStyle: const TextStyle(color: DesignTokens.warmGold),
        prefixIconColor: Colors.white70,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DesignTokens.warmGold, width: 1.4),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: DesignTokens.warmGold,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: DesignTokens.warmGold,
          textStyle: const TextStyle(
            fontFamily: DesignTokens.bodyFont,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DesignTokens.warmGold,
          foregroundColor: Colors.black,
          textStyle: const TextStyle(
            fontFamily: DesignTokens.bodyFont,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }
}

/// Fade + gentle scale, so see-through pages cross-dissolve over the 3D scene
/// instead of sliding two transparent layers past each other.
class _FadeScaleTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeScaleTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    final out = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeInCubic);
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0).animate(out),
      child: FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }
}
