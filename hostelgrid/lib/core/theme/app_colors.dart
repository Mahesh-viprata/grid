import 'package:flutter/material.dart';

/// Crisp White & Modern Teal semantic color tokens.
/// Supports full Light (Airy Snow + Vibrant Modern Teal) and
/// Dark (Deep Slate Teal + Luminous Mint-Teal) parity via `context.hg`.
@immutable
class HgColors extends ThemeExtension<HgColors> {
  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceTonal;
  final Color border;
  final Color borderStrong;

  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;

  final Color brand;
  final Color brandPressed;
  final Color brandSoft;
  final Color onBrand;

  // Signature Obsidian Vault & Champagne Brass tokens
  final Color heroStart;
  final Color heroEnd;
  final Color heroSurfaceGlass;
  final Color heroBorderGlass;
  final Color heroInk;
  final Color heroInkMuted;
  final Color heroAccent;

  final Color gold;
  final Color goldSoft;
  final Color vault;

  // Coherent 4-State Bed Semantic Tokens
  final Color vacant;
  final Color vacantSoft;
  final Color vacantBorder;

  final Color occupied;
  final Color occupiedSoft;
  final Color occupiedBorder;

  final Color vacating;
  final Color vacatingSoft;
  final Color vacatingBorder;

  final Color advanceHold;
  final Color advanceHoldSoft;
  final Color advanceHoldBorder;

  // Financial / Alert Semantic Tokens (Strictly reserved for overdue/breach/danger)
  final Color danger;
  final Color dangerSoft;
  final Color dangerBorder;

  final Color warning;
  final Color warningSoft;
  final Color warningBorder;

  final Color success;
  final Color successSoft;

  final bool isDark;

  const HgColors({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceTonal,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.brand,
    required this.brandPressed,
    required this.brandSoft,
    required this.onBrand,
    required this.heroStart,
    required this.heroEnd,
    required this.heroSurfaceGlass,
    required this.heroBorderGlass,
    required this.heroInk,
    required this.heroInkMuted,
    required this.heroAccent,
    required this.gold,
    required this.goldSoft,
    required this.vault,
    required this.vacant,
    required this.vacantSoft,
    required this.vacantBorder,
    required this.occupied,
    required this.occupiedSoft,
    required this.occupiedBorder,
    required this.vacating,
    required this.vacatingSoft,
    required this.vacatingBorder,
    required this.advanceHold,
    required this.advanceHoldSoft,
    required this.advanceHoldBorder,
    required this.danger,
    required this.dangerSoft,
    required this.dangerBorder,
    required this.warning,
    required this.warningSoft,
    required this.warningBorder,
    required this.success,
    required this.successSoft,
    required this.isDark,
  });

  /// Crisp architectural contact shadow (subtle airy slate-teal tint).
  List<BoxShadow> get cardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0D0F2E2B),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ];

  /// Elevated glow shadow for Vibrant Teal Hero surfaces.
  List<BoxShadow> get heroShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x7A000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x2B0D9488),
            blurRadius: 20,
            spreadRadius: -4,
            offset: Offset(0, 10),
          ),
        ];

  /// Adaptive Crisp White (Light) / Deep Slate-Teal (Dark) Floating Dock shadow.
  List<BoxShadow> get dockShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 24,
            spreadRadius: -4,
            offset: Offset(0, 10),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x1A0B4D46),
            blurRadius: 22,
            spreadRadius: -4,
            offset: Offset(0, 8),
          ),
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ];

  static const HgColors light = HgColors(
    canvas: Color(0xFFF6FAF9),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFAFDFC),
    surfaceTonal: Color(0xFFEDF5F3),
    border: Color(0xFFDCE8E5),
    borderStrong: Color(0xFFC2D6D1),
    ink: Color(0xFF0F172A),
    inkSecondary: Color(0xFF475569),
    inkMuted: Color(0xFF64748B),
    brand: Color(0xFF0D9488),
    brandPressed: Color(0xFF0F766E),
    brandSoft: Color(0xFFE6F7F5),
    onBrand: Color(0xFFFFFFFF),
    heroStart: Color(0xFF0B6E66),
    heroEnd: Color(0xFF0FA396),
    heroSurfaceGlass: Color(0x22FFFFFF),
    heroBorderGlass: Color(0x45FFFFFF),
    heroInk: Color(0xFFFFFFFF),
    heroInkMuted: Color(0xFFCCFBF1),
    heroAccent: Color(0xFF5EEAD4),
    gold: Color(0xFF0F766E),
    goldSoft: Color(0xFFE6F7F5),
    vault: Color(0xFF0D9488),
    vacant: Color(0xFF10B981),
    vacantSoft: Color(0xFFECFDF5),
    vacantBorder: Color(0xFFA7F3D0),
    occupied: Color(0xFF0284C7),
    occupiedSoft: Color(0xFFF0F9FF),
    occupiedBorder: Color(0xFFBAE6FD),
    vacating: Color(0xFFD97706),
    vacatingSoft: Color(0xFFFFFBEB),
    vacatingBorder: Color(0xFFFDE68A),
    advanceHold: Color(0xFF7C3AED),
    advanceHoldSoft: Color(0xFFF5F3FF),
    advanceHoldBorder: Color(0xFFDDD6FE),
    danger: Color(0xFFE11D48),
    dangerSoft: Color(0xFFFFF1F2),
    dangerBorder: Color(0xFFFECDD3),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFFFBEB),
    warningBorder: Color(0xFFFDE68A),
    success: Color(0xFF10B981),
    successSoft: Color(0xFFECFDF5),
    isDark: false,
  );

  static const HgColors dark = HgColors(
    canvas: Color(0xFF081113),
    surface: Color(0xFF0F1A1D),
    surfaceElevated: Color(0xFF152428),
    surfaceTonal: Color(0xFF122024),
    border: Color(0xFF1E3238),
    borderStrong: Color(0xFF2B464E),
    ink: Color(0xFFF1F8F7),
    inkSecondary: Color(0xFF9BB5B8),
    inkMuted: Color(0xFF678287),
    brand: Color(0xFF2DD4BF),
    brandPressed: Color(0xFF14B8A6),
    brandSoft: Color(0xFF0D2D2B),
    onBrand: Color(0xFF06211F),
    heroStart: Color(0xFF0A3D38),
    heroEnd: Color(0xFF0F625A),
    heroSurfaceGlass: Color(0x1CFFFFFF),
    heroBorderGlass: Color(0x405EEAD4),
    heroInk: Color(0xFFF8FFFE),
    heroInkMuted: Color(0xFFB5DFDA),
    heroAccent: Color(0xFF5EEAD4),
    gold: Color(0xFF2DD4BF),
    goldSoft: Color(0xFF0D2D2B),
    vault: Color(0xFF0F5952),
    vacant: Color(0xFF34D399),
    vacantSoft: Color(0xFF09241B),
    vacantBorder: Color(0xFF145742),
    occupied: Color(0xFF38BDF8),
    occupiedSoft: Color(0xFF0B2236),
    occupiedBorder: Color(0xFF194B75),
    vacating: Color(0xFFFBBF24),
    vacatingSoft: Color(0xFF291C07),
    vacatingBorder: Color(0xFF66430B),
    advanceHold: Color(0xFFA78BFA),
    advanceHoldSoft: Color(0xFF1E1338),
    advanceHoldBorder: Color(0xFF4C2E85),
    danger: Color(0xFFFB7185),
    dangerSoft: Color(0xFF2B1018),
    dangerBorder: Color(0xFF7A192D),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF291C07),
    warningBorder: Color(0xFF66430B),
    success: Color(0xFF34D399),
    successSoft: Color(0xFF09241B),
    isDark: true,
  );

  @override
  HgColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceTonal,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? brand,
    Color? brandPressed,
    Color? brandSoft,
    Color? onBrand,
    Color? heroStart,
    Color? heroEnd,
    Color? heroSurfaceGlass,
    Color? heroBorderGlass,
    Color? heroInk,
    Color? heroInkMuted,
    Color? heroAccent,
    Color? gold,
    Color? goldSoft,
    Color? vault,
    Color? vacant,
    Color? vacantSoft,
    Color? vacantBorder,
    Color? occupied,
    Color? occupiedSoft,
    Color? occupiedBorder,
    Color? vacating,
    Color? vacatingSoft,
    Color? vacatingBorder,
    Color? advanceHold,
    Color? advanceHoldSoft,
    Color? advanceHoldBorder,
    Color? danger,
    Color? dangerSoft,
    Color? dangerBorder,
    Color? warning,
    Color? warningSoft,
    Color? warningBorder,
    Color? success,
    Color? successSoft,
    bool? isDark,
  }) {
    return HgColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceTonal: surfaceTonal ?? this.surfaceTonal,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      brand: brand ?? this.brand,
      brandPressed: brandPressed ?? this.brandPressed,
      brandSoft: brandSoft ?? this.brandSoft,
      onBrand: onBrand ?? this.onBrand,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      heroSurfaceGlass: heroSurfaceGlass ?? this.heroSurfaceGlass,
      heroBorderGlass: heroBorderGlass ?? this.heroBorderGlass,
      heroInk: heroInk ?? this.heroInk,
      heroInkMuted: heroInkMuted ?? this.heroInkMuted,
      heroAccent: heroAccent ?? this.heroAccent,
      gold: gold ?? this.gold,
      goldSoft: goldSoft ?? this.goldSoft,
      vault: vault ?? this.vault,
      vacant: vacant ?? this.vacant,
      vacantSoft: vacantSoft ?? this.vacantSoft,
      vacantBorder: vacantBorder ?? this.vacantBorder,
      occupied: occupied ?? this.occupied,
      occupiedSoft: occupiedSoft ?? this.occupiedSoft,
      occupiedBorder: occupiedBorder ?? this.occupiedBorder,
      vacating: vacating ?? this.vacating,
      vacatingSoft: vacatingSoft ?? this.vacatingSoft,
      vacatingBorder: vacatingBorder ?? this.vacatingBorder,
      advanceHold: advanceHold ?? this.advanceHold,
      advanceHoldSoft: advanceHoldSoft ?? this.advanceHoldSoft,
      advanceHoldBorder: advanceHoldBorder ?? this.advanceHoldBorder,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      warningBorder: warningBorder ?? this.warningBorder,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  HgColors lerp(ThemeExtension<HgColors>? other, double t) {
    if (other is! HgColors) return this;
    return HgColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceTonal: Color.lerp(surfaceTonal, other.surfaceTonal, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandPressed: Color.lerp(brandPressed, other.brandPressed, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      heroSurfaceGlass: Color.lerp(heroSurfaceGlass, other.heroSurfaceGlass, t)!,
      heroBorderGlass: Color.lerp(heroBorderGlass, other.heroBorderGlass, t)!,
      heroInk: Color.lerp(heroInk, other.heroInk, t)!,
      heroInkMuted: Color.lerp(heroInkMuted, other.heroInkMuted, t)!,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldSoft: Color.lerp(goldSoft, other.goldSoft, t)!,
      vault: Color.lerp(vault, other.vault, t)!,
      vacant: Color.lerp(vacant, other.vacant, t)!,
      vacantSoft: Color.lerp(vacantSoft, other.vacantSoft, t)!,
      vacantBorder: Color.lerp(vacantBorder, other.vacantBorder, t)!,
      occupied: Color.lerp(occupied, other.occupied, t)!,
      occupiedSoft: Color.lerp(occupiedSoft, other.occupiedSoft, t)!,
      occupiedBorder: Color.lerp(occupiedBorder, other.occupiedBorder, t)!,
      vacating: Color.lerp(vacating, other.vacating, t)!,
      vacatingSoft: Color.lerp(vacatingSoft, other.vacatingSoft, t)!,
      vacatingBorder: Color.lerp(vacatingBorder, other.vacatingBorder, t)!,
      advanceHold: Color.lerp(advanceHold, other.advanceHold, t)!,
      advanceHoldSoft: Color.lerp(advanceHoldSoft, other.advanceHoldSoft, t)!,
      advanceHoldBorder: Color.lerp(advanceHoldBorder, other.advanceHoldBorder, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension HgThemeContext on BuildContext {
  HgColors get hg {
    final ext = Theme.of(this).extension<HgColors>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? HgColors.dark
        : HgColors.light;
  }

  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;
}

/// Backward-compatible static color tokens aligned to Crisp White & Modern Teal.
class AppColors {
  // Brand Primary & Accents
  static const Color primary = Color(0xFF0D9488); // Modern Emerald-Teal
  static const Color primaryHover = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFF2DD4BF); // Luminous Mint-Teal
  static const Color primaryContainer = Color(0xFFE6F7F5);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Secondary & Accents
  static const Color secondary = Color(0xFF10B981); // Fresh Emerald
  static const Color secondaryContainer = Color(0xFFECFDF5);
  static const Color tertiary = Color(0xFF0284C7); // Ocean Blue

  // Status Colors
  static const Color amberDues = Color(0xFFD97706);
  static const Color amberContainer = Color(0xFFFFFBEB);
  static const Color roseNotice = Color(0xFFE11D48); // Crisp Crimson
  static const Color roseContainer = Color(0xFFFFF1F2);
  static const Color orangeVacating = Color(0xFFD97706);
  static const Color orangeContainer = Color(0xFFFFFBEB);
  static const Color purpleAdvance = Color(0xFF7C3AED); // Violet Hold
  static const Color purpleContainer = Color(0xFFF5F3FF);

  // Neutral Surfaces (Light - Crisp White & Snow Pearl)
  static const Color background = Color(0xFFF6FAF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFEDF5F3);
  static const Color border = Color(0xFFDCE8E5);
  static const Color borderLight = Color(0xFFC2D6D1);

  // Text Hierarchy
  static const Color textMain = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  // Dark Theme Palette (Deep Slate Teal)
  static const Color darkBackground = Color(0xFF081113);
  static const Color darkSurface = Color(0xFF0F1A1D);
  static const Color darkCard = Color(0xFF152428);
  static const Color darkBorder = Color(0xFF1E3238);
  static const Color darkTextMain = Color(0xFFF1F8F7);
  static const Color darkTextSecondary = Color(0xFF9BB5B8);

  // Adaptive Helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color backgroundOf(BuildContext context) => context.hg.canvas;
  static Color surfaceOf(BuildContext context) => context.hg.surface;
  static Color cardOf(BuildContext context) => context.hg.surfaceElevated;
  static Color surfaceSubtleOf(BuildContext context) => context.hg.surfaceTonal;
  static Color borderOf(BuildContext context) => context.hg.border;
  static Color textMainOf(BuildContext context) => context.hg.ink;
  static Color textSecondaryOf(BuildContext context) => context.hg.inkSecondary;
  static Color textMutedOf(BuildContext context) => context.hg.inkMuted;
}
