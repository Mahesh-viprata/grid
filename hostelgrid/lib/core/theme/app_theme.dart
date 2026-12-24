import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/shared_prefs_service.dart';
import 'app_colors.dart';

class AppTheme {
  static const String fontFamily = 'PlusJakartaSans';
  static const String displayFontFamily = 'Outfit';

  /// Live theme mode notifier listened to by `HostelGridApp`.
  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static const String _themePrefKey = 'theme_mode';

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// Sculptural Outfit display style for headlines, KPI figures, and bed codes.
  static TextStyle display({
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? letterSpacing,
    double? height,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? (fontSize >= 24 ? -0.6 : -0.3),
      height: height,
      fontFeatures: tabular ? tabularFigures : null,
    );
  }

  static void initThemeMode(SharedPrefsService prefs) {
    final saved = prefs.getString(_themePrefKey);
    themeModeNotifier.value = _parseMode(saved);
  }

  static Future<void> setThemeMode(
      ThemeMode mode, [SharedPrefsService? prefs]) async {
    themeModeNotifier.value = mode;
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    if (prefs != null) {
      await prefs.setString(_themePrefKey, raw);
    }
  }

  static ThemeMode _parseMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static TextTheme _buildTextTheme(Color ink, Color secondary, Color muted) {
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
        height: 1.12,
        color: ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        height: 1.2,
        color: ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 19.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 17.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.3,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        height: 1.35,
        color: ink,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: secondary,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        color: ink,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: secondary,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: muted,
      ),
    );
  }

  static ThemeData get lightTheme => _buildTheme(Brightness.light, HgColors.light);

  static ThemeData get darkTheme => _buildTheme(Brightness.dark, HgColors.dark);

  static ThemeData _buildTheme(Brightness brightness, HgColors hg) {
    final isDark = brightness == Brightness.dark;
    final textTheme = _buildTextTheme(hg.ink, hg.inkSecondary, hg.inkMuted);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      textTheme: textTheme,
      primaryColor: hg.brand,
      scaffoldBackgroundColor: hg.canvas,
      extensions: [hg],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: hg.brand,
        onPrimary: hg.onBrand,
        primaryContainer: hg.brandSoft,
        onPrimaryContainer: hg.brand,
        secondary: hg.success,
        onSecondary: Colors.white,
        secondaryContainer: hg.successSoft,
        onSecondaryContainer: hg.success,
        error: hg.danger,
        onError: Colors.white,
        surface: hg.surface,
        onSurface: hg.ink,
        surfaceContainerHighest: hg.surfaceTonal,
        outline: hg.border,
        outlineVariant: hg.border,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: hg.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: hg.ink,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          color: hg.ink,
          fontSize: 20.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        iconTheme: IconThemeData(color: hg.ink, size: 22),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: hg.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: hg.brandSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? hg.brand : hg.inkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? hg.brand : hg.inkMuted,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: hg.onBrand,
        unselectedLabelColor: hg.inkSecondary,
        indicatorColor: hg.brand,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return hg.brand;
            return hg.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return hg.onBrand;
            return hg.ink;
          }),
          iconColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return hg.onBrand;
            return hg.inkSecondary;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: hg.border)),
          textStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: fontFamily,
              color: selected ? hg.onBrand : hg.ink,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              fontSize: 12.5,
            );
          }),
        ),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: hg.surface,
        selectedColor: hg.brand,
        disabledColor: hg.surfaceTonal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: const StadiumBorder(),
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              fontFamily: fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: hg.onBrand,
            );
          }
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: hg.inkSecondary,
          );
        }),
        side: BorderSide(color: hg.border),
        checkmarkColor: hg.onBrand,
      ),
      cardTheme: CardThemeData(
        color: hg.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: hg.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: hg.brand,
          foregroundColor: hg.onBrand,
          disabledBackgroundColor: hg.surfaceTonal,
          disabledForegroundColor: hg.inkMuted,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: hg.brand,
          foregroundColor: hg.onBrand,
          elevation: 0,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: hg.ink,
          side: BorderSide(color: hg.borderStrong),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: hg.brand,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? hg.surfaceElevated : hg.surface,
        helperMaxLines: 2,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: hg.inkMuted,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          color: hg.inkSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        floatingLabelStyle: TextStyle(
          fontFamily: fontFamily,
          color: hg.brand,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hg.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hg.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hg.brand, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hg.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: hg.danger, width: 1.8),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: hg.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: hg.border),
        ),
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          color: hg.ink,
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: hg.inkSecondary,
          fontSize: 14,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: hg.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? hg.surfaceElevated : const Color(0xFF0F2E2B),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Color(0xFFFFFFFF),
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: hg.border,
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return hg.onBrand;
          return hg.inkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return hg.brand;
          return hg.surfaceTonal;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return hg.brand;
          return hg.borderStrong;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return hg.brand;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(hg.onBrand),
        side: BorderSide(color: hg.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: hg.inkSecondary,
        textColor: hg.ink,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: hg.ink,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.5,
          color: hg.inkSecondary,
        ),
      ),
    );
  }
}
