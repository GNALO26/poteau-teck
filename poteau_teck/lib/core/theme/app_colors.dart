import 'package:flutter/material.dart';

/// Palette de marque Poteau Teck.
///
/// Les couleurs de « papier » sont volontairement indépendantes du thème :
/// un document imprimé reste blanc avec une encre sombre.
abstract final class AppColors {
  // Marque
  static const Color green = Color(0xFF1F7A4D);
  static const Color greenDeep = Color(0xFF145A38);
  static const Color greenSoft = Color(0xFF3FA871);
  static const Color greenTint = Color(0xFFE3F1E9);
  static const Color greenTintDark = Color(0xFF173325);
  static const Color greenOnDark = Color(0xFF7BD3A1);

  // Neutres clairs
  static const Color cream = Color(0xFFF6F5F1);
  static const Color white = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF1A1A17);
  static const Color muted = Color(0xFF6B6A62);
  static const Color line = Color(0xFFE4E2DA);
  static const Color lineSoft = Color(0xFFEFEDE6);

  // Neutres sombres
  static const Color coal = Color(0xFF141412);
  static const Color coalSurface = Color(0xFF1F1F1C);
  static const Color coalRaised = Color(0xFF262622);
  static const Color coalLine = Color(0xFF33332E);
  static const Color paperOnDark = Color(0xFFF1F0EA);
  static const Color mutedOnDark = Color(0xFFA8A69C);

  // Alertes
  static const Color red = Color(0xFFB3261E);
  static const Color redTint = Color(0xFFFBE3E1);
  static const Color redDark = Color(0xFFFF8A80);
  static const Color redTintDark = Color(0xFF3D1816);

  static const Color amber = Color(0xFFA14A00);
  static const Color amberTint = Color(0xFFFFF1D6);
  static const Color amberDark = Color(0xFFF2A65A);
  static const Color amberTintDark = Color(0xFF3A2A10);

  // Papier (document)
  static const Color paper = Color(0xFFFFFFFF);
  static const Color paperInk = Color(0xFF1A1A17);
  static const Color paperMuted = Color(0xFF6B6A62);
  static const Color paperLine = Color(0xFFCFCDC3);
  static const Color paperLineSoft = Color(0xFFE4E2DA);
  static const Color paperTint = Color(0xFFE3F1E9);
}

/// Couleurs sémantiques propres à l'application, en complément du
/// [ColorScheme] Material 3 (qui ne définit pas d'état « avertissement »).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.lineSoft,
    required this.text,
    required this.muted,
    required this.primary,
    required this.primaryDeep,
    required this.primaryTint,
    required this.onPrimaryTint,
    required this.warning,
    required this.warningTint,
    required this.onWarningTint,
    required this.danger,
    required this.dangerTint,
    required this.onDangerTint,
    required this.inputFill,
    required this.paper,
    required this.paperInk,
    required this.paperMuted,
    required this.paperLine,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color line;
  final Color lineSoft;
  final Color text;
  final Color muted;
  final Color primary;
  final Color primaryDeep;
  final Color primaryTint;
  final Color onPrimaryTint;
  final Color warning;
  final Color warningTint;
  final Color onWarningTint;
  final Color danger;
  final Color dangerTint;
  final Color onDangerTint;
  final Color inputFill;
  final Color paper;
  final Color paperInk;
  final Color paperMuted;
  final Color paperLine;

  static const AppPalette light = AppPalette(
    background: AppColors.cream,
    surface: AppColors.white,
    surfaceAlt: Color(0xFFFBFAF6),
    line: AppColors.line,
    lineSoft: AppColors.lineSoft,
    text: AppColors.ink,
    muted: AppColors.muted,
    primary: AppColors.green,
    primaryDeep: AppColors.greenDeep,
    primaryTint: AppColors.greenTint,
    onPrimaryTint: AppColors.greenDeep,
    warning: AppColors.amber,
    warningTint: AppColors.amberTint,
    onWarningTint: Color(0xFF7A3700),
    danger: AppColors.red,
    dangerTint: AppColors.redTint,
    onDangerTint: Color(0xFF7F1D1A),
    inputFill: AppColors.cream,
    paper: AppColors.paper,
    paperInk: AppColors.paperInk,
    paperMuted: AppColors.paperMuted,
    paperLine: AppColors.paperLine,
  );

  static const AppPalette dark = AppPalette(
    background: AppColors.coal,
    surface: AppColors.coalSurface,
    surfaceAlt: AppColors.coalRaised,
    line: AppColors.coalLine,
    lineSoft: Color(0xFF2A2A26),
    text: AppColors.paperOnDark,
    muted: AppColors.mutedOnDark,
    primary: AppColors.greenSoft,
    primaryDeep: AppColors.greenOnDark,
    primaryTint: AppColors.greenTintDark,
    onPrimaryTint: AppColors.greenOnDark,
    warning: AppColors.amberDark,
    warningTint: AppColors.amberTintDark,
    onWarningTint: Color(0xFFFFDCC2),
    danger: AppColors.redDark,
    dangerTint: AppColors.redTintDark,
    onDangerTint: Color(0xFFFFDAD6),
    inputFill: AppColors.coalRaised,
    paper: AppColors.paper,
    paperInk: AppColors.paperInk,
    paperMuted: AppColors.paperMuted,
    paperLine: AppColors.paperLine,
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? line,
    Color? lineSoft,
    Color? text,
    Color? muted,
    Color? primary,
    Color? primaryDeep,
    Color? primaryTint,
    Color? onPrimaryTint,
    Color? warning,
    Color? warningTint,
    Color? onWarningTint,
    Color? danger,
    Color? dangerTint,
    Color? onDangerTint,
    Color? inputFill,
    Color? paper,
    Color? paperInk,
    Color? paperMuted,
    Color? paperLine,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      line: line ?? this.line,
      lineSoft: lineSoft ?? this.lineSoft,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primaryTint: primaryTint ?? this.primaryTint,
      onPrimaryTint: onPrimaryTint ?? this.onPrimaryTint,
      warning: warning ?? this.warning,
      warningTint: warningTint ?? this.warningTint,
      onWarningTint: onWarningTint ?? this.onWarningTint,
      danger: danger ?? this.danger,
      dangerTint: dangerTint ?? this.dangerTint,
      onDangerTint: onDangerTint ?? this.onDangerTint,
      inputFill: inputFill ?? this.inputFill,
      paper: paper ?? this.paper,
      paperInk: paperInk ?? this.paperInk,
      paperMuted: paperMuted ?? this.paperMuted,
      paperLine: paperLine ?? this.paperLine,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineSoft: Color.lerp(lineSoft, other.lineSoft, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t)!,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t)!,
      onPrimaryTint: Color.lerp(onPrimaryTint, other.onPrimaryTint, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningTint: Color.lerp(warningTint, other.warningTint, t)!,
      onWarningTint: Color.lerp(onWarningTint, other.onWarningTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      onDangerTint: Color.lerp(onDangerTint, other.onDangerTint, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      paperInk: Color.lerp(paperInk, other.paperInk, t)!,
      paperMuted: Color.lerp(paperMuted, other.paperMuted, t)!,
      paperLine: Color.lerp(paperLine, other.paperLine, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get texts => Theme.of(this).textTheme;
}
