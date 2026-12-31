import 'dart:ui';
import 'package:flutter/material.dart';

/// Unified InjaDesk Design Tokens & Soft Pastel-Glassmorphism Theme System.
///
/// Single Source of Truth synced 1:1 with `injadesk.com` (`web/src/app/globals.css`)
/// and official brand palettes (`Pallet-1.jpeg` & `Pallet-2.jpeg`).
/// Shared across Windows, Android, macOS, Linux, and iOS.
class InjaPalette {
  final Brightness brightness;
  final Color cyan;
  final Color cyanSoft;
  final Color violet;
  final Color violetSoft;
  final Color indigo;
  final Color indigoSoft;
  final Color emerald;
  final Color emeraldSoft;
  final Color amber;
  final Color amberSoft;
  final Color coral;
  final Color coralSoft;
  final Color bg;
  final Color bgSubtle;
  final Color surface;
  final Color surfaceGlass;
  final Color border;
  final Color borderStrong;
  final Color fg;
  final Color fgSecondary;
  final Color fgMuted;

  /// Soft pastel control colors specified in INJADESK-SPEC-V1 §7.1 & §9.1.
  final Color exitPastelBg;
  final Color exitPastelFg;
  final Color restartPastelBg;
  final Color restartPastelFg;
  final Color warningBorder;
  final Color sessionBorderPurple;

  const InjaPalette({
    required this.brightness,
    required this.cyan,
    required this.cyanSoft,
    required this.violet,
    required this.violetSoft,
    required this.indigo,
    required this.indigoSoft,
    required this.emerald,
    required this.emeraldSoft,
    required this.amber,
    required this.amberSoft,
    required this.coral,
    required this.coralSoft,
    required this.bg,
    required this.bgSubtle,
    required this.surface,
    required this.surfaceGlass,
    required this.border,
    required this.borderStrong,
    required this.fg,
    required this.fgSecondary,
    required this.fgMuted,
    required this.exitPastelBg,
    required this.exitPastelFg,
    required this.restartPastelBg,
    required this.restartPastelFg,
    required this.warningBorder,
    required this.sessionBorderPurple,
  });

  /// Default Light Theme (Spec §1: default is always calm Light).
  static const InjaPalette light = InjaPalette(
    brightness: Brightness.light,
    cyan: Color(0xFF00B4D8),
    cyanSoft: Color(0x2400B4D8),
    violet: Color(0xFF7E3AF2),
    violetSoft: Color(0x217E3AF2),
    indigo: Color(0xFF3B5BDB),
    indigoSoft: Color(0x213B5BDB),
    emerald: Color(0xFF10B981),
    emeraldSoft: Color(0x2110B981),
    amber: Color(0xFFD97706),
    amberSoft: Color(0x24FFB000),
    coral: Color(0xFFE11D48),
    coralSoft: Color(0x1FE11D48),
    bg: Color(0xFFF6F9FE),
    bgSubtle: Color(0xFFEDF2FB),
    surface: Color(0xFFFFFFFF),
    surfaceGlass: Color(0xD9FFFFFF),
    border: Color(0xFFDDE6F3),
    borderStrong: Color(0xFFC4D3E8),
    fg: Color(0xFF0D121F),
    fgSecondary: Color(0xFF334155),
    fgMuted: Color(0xFF5B6B82),
    exitPastelBg: Color(0xFFFFE4E8),
    exitPastelFg: Color(0xFFBE123C),
    restartPastelBg: Color(0xFFDFFAF0),
    restartPastelFg: Color(0xFF047857),
    warningBorder: Color(0xFFF59E0B),
    sessionBorderPurple: Color(0xFF8B5CF6),
  );

  /// Soft Deep-Navy Dark Theme (WCAG AA/AAA tuned, derived from logo `#0D121F`).
  static const InjaPalette dark = InjaPalette(
    brightness: Brightness.dark,
    cyan: Color(0xFF22D3EE),
    cyanSoft: Color(0x2922D3EE),
    violet: Color(0xFF9D6BFF),
    violetSoft: Color(0x2E9D6BFF),
    indigo: Color(0xFF5C7CFA),
    indigoSoft: Color(0x2B5C7CFA),
    emerald: Color(0xFF34D399),
    emeraldSoft: Color(0x2634D399),
    amber: Color(0xFFFBBF24),
    amberSoft: Color(0x26FBBF24),
    coral: Color(0xFFFB7185),
    coralSoft: Color(0x29FB7185),
    bg: Color(0xFF090E1A),
    bgSubtle: Color(0xFF11192C),
    surface: Color(0xFF111A2E),
    surfaceGlass: Color(0xCC111A2E),
    border: Color(0xFF1E2D47),
    borderStrong: Color(0xFF32476B),
    fg: Color(0xFFF1F5F9),
    fgSecondary: Color(0xFFCBD5E1),
    fgMuted: Color(0xFF94A3B8),
    exitPastelBg: Color(0x38FB7185),
    exitPastelFg: Color(0xFFFDA4AF),
    restartPastelBg: Color(0x3334D399),
    restartPastelFg: Color(0xFF6EE7B7),
    warningBorder: Color(0xFFFBBF24),
    sessionBorderPurple: Color(0xFFA78BFA),
  );

  LinearGradient get brandGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cyan, indigo, violet],
        stops: const [0.0, 0.52, 1.0],
      );

  /// Soft pastel atmospheric canvas gradient for Installer & Main Window.
  LinearGradient get canvasGradient => brightness == Brightness.light
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF4F8FF),
            Color(0xFFF8F5FF),
            Color(0xFFF1FAFC),
          ],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF090E1A),
            Color(0xFF0E1428),
            Color(0xFF0A1624),
          ],
        );
}

class InjaTheme {
  static const String fontFamilyFa = 'Vazirmatn';
  static const String fontFamilyHeadingFa = 'Estedad';
  static const String fontFamilyCode = 'JetBrainsMono';
  static const Duration themeTransitionDuration = Duration(milliseconds: 360);

  /// Recommended balanced Desktop Main Window size (Spec §7.1: fits 1366x768 & 1920x1080 nicely).
  static const Size mainWindowSize = Size(920, 620);

  static InjaPalette paletteOf(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? InjaPalette.dark
        : InjaPalette.light;
  }

  static ThemeData build(Brightness brightness) {
    final p = brightness == Brightness.dark ? InjaPalette.dark : InjaPalette.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.violet,
      onPrimary: Colors.white,
      secondary: p.cyan,
      onSecondary: const Color(0xFF090E1A),
      tertiary: p.emerald,
      onTertiary: Colors.white,
      error: p.coral,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.fg,
      outline: p.border,
      outlineVariant: p.borderStrong,
      surfaceContainerHighest: p.bgSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamilyFa,
      scaffoldBackgroundColor: p.bg,
      dividerColor: p.border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.violet, width: 1.6),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.fgMuted.withOpacity(0.45);
          }
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return brightness == Brightness.dark
              ? const Color(0xFFF1F5F9)
              : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.border.withOpacity(0.5);
          }
          if (states.contains(WidgetState.selected)) {
            return p.violet;
          }
          return brightness == Brightness.dark
              ? const Color(0xFF334155)
              : const Color(0xFFCBD5E1);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.border.withOpacity(0.6);
          }
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return brightness == Brightness.dark
              ? const Color(0xFF64748B)
              : const Color(0xFF94A3B8);
        }),
        trackOutlineWidth: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? 0.0 : 1.4,
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: p.fg, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(color: p.fg, fontWeight: FontWeight.w600),
        bodyMedium: TextStyle(color: p.fgSecondary, height: 1.5),
        bodySmall: TextStyle(color: p.fgMuted, height: 1.45),
      ),
    );
  }

  /// Soft Glassmorphism card container with subtle neon/brand halo.
  static Widget glassCard({
    required InjaPalette palette,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    double radius = 18,
    Color? borderColor,
    bool highlighted = false,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: palette.surfaceGlass,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: borderColor ??
                  (highlighted ? palette.violet.withOpacity(0.45) : palette.border),
              width: highlighted ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: (highlighted ? palette.violet : palette.indigo)
                    .withOpacity(palette.brightness == Brightness.dark ? 0.18 : 0.08),
                blurRadius: highlighted ? 24 : 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
