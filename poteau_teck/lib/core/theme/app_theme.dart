import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Thèmes clair et sombre, construits sur la palette Poteau Teck.
abstract final class AppTheme {
  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;

    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      brightness: brightness,
    ).copyWith(
      primary: palette.primary,
      onPrimary: isDark ? const Color(0xFF0B1F15) : Colors.white,
      primaryContainer: palette.primaryTint,
      onPrimaryContainer: palette.onPrimaryTint,
      secondary: palette.primaryDeep,
      onSecondary: isDark ? const Color(0xFF0B1F15) : Colors.white,
      secondaryContainer: palette.primaryTint,
      onSecondaryContainer: palette.onPrimaryTint,
      tertiary: palette.warning,
      onTertiary: Colors.white,
      tertiaryContainer: palette.warningTint,
      onTertiaryContainer: palette.onWarningTint,
      error: palette.danger,
      onError: isDark ? const Color(0xFF3D0A08) : Colors.white,
      errorContainer: palette.dangerTint,
      onErrorContainer: palette.onDangerTint,
      surface: palette.background,
      onSurface: palette.text,
      onSurfaceVariant: palette.muted,
      outline: palette.line,
      outlineVariant: palette.lineSoft,
      surfaceContainerLowest: palette.surface,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surfaceAlt,
      surfaceContainerHigh: palette.surfaceAlt,
      surfaceContainerHighest: palette.surfaceAlt,
      inverseSurface: isDark ? AppColors.paperOnDark : AppColors.ink,
      onInverseSurface: isDark ? AppColors.ink : AppColors.paperOnDark,
      inversePrimary: isDark ? AppColors.greenDeep : AppColors.greenSoft,
      surfaceTint: Colors.transparent,
    );

    final TextTheme textTheme = AppTypography.textTheme(palette.text);

    const RoundedRectangleBorder cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      dividerColor: palette.line,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: palette.text, size: 24),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 2,
        toolbarHeight: 60,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 18),
        iconTheme: IconThemeData(color: palette.text, size: 24),
        shape: Border(bottom: BorderSide(color: palette.lineSoft)),
      ),
      cardTheme: CardTheme(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: isDark ? Colors.black54 : const Color(0x14000000),
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: cardShape.copyWith(
          side: BorderSide(color: palette.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.inputFill,
        isDense: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.muted,
          fontWeight: FontWeight.w500,
          fontSize: 15,
        ),
        labelStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.muted,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        floatingLabelStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.primary,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        prefixIconColor: palette.muted,
        suffixIconColor: palette.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.danger, width: 1.6),
        ),
        errorStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.danger,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          backgroundColor: palette.primary,
          foregroundColor: isDark ? const Color(0xFF0B1F15) : Colors.white,
          disabledBackgroundColor: palette.line,
          disabledForegroundColor: palette.muted,
          textStyle: textTheme.labelLarge,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: palette.primary,
          side: BorderSide(color: palette.primary, width: 1.5),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          textStyle: textTheme.labelLarge,
          minimumSize: const Size(48, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: palette.text,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.primaryTint,
        selectedColor: palette.primary,
        disabledColor: palette.lineSoft,
        labelStyle: textTheme.labelSmall?.copyWith(
          color: palette.onPrimaryTint,
          fontSize: 12,
        ),
        secondaryLabelStyle: textTheme.labelSmall,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primary,
        foregroundColor: isDark ? const Color(0xFF0B1F15) : Colors.white,
        elevation: 4,
        focusElevation: 4,
        hoverElevation: 5,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        scrimColor: Colors.black.withOpacity(0.45),
        shape: const RoundedRectangleBorder(),
        width: 300,
      ),
      dialogTheme: DialogTheme(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withOpacity(0.45),
        showDragHandle: false,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        constraints: const BoxConstraints(maxWidth: 680),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.paperOnDark : AppColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? AppColors.ink : AppColors.paperOnDark,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: isDark ? AppColors.greenDeep : AppColors.greenOnDark,
        elevation: 6,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.lineSoft,
        circularTrackColor: palette.lineSoft,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.primary,
        selectionColor: palette.primary.withOpacity(0.22),
        selectionHandleColor: palette.primary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return isDark ? const Color(0xFF0B1F15) : Colors.white;
          }
          return palette.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.line;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(
          isDark ? const Color(0xFF0B1F15) : Colors.white,
        ),
        side: BorderSide(color: palette.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.line),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.muted,
        textColor: palette.text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: palette.primary,
        headerForegroundColor: isDark ? const Color(0xFF0B1F15) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? AppColors.paperOnDark : AppColors.ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: isDark ? AppColors.ink : AppColors.paperOnDark,
        ),
      ),
    );
  }
}
