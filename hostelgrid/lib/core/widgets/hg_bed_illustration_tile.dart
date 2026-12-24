import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

enum HgBedVisualState { vacant, occupied, vacating, advanceHold }

/// Custom-painted top-down architectural bed illustration (headboard, sculpted
/// pillow, mattress frame, and folded duvet blanket with crease).
/// Pure vector Canvas painting — 100% offline, crisp at any DPI, zero lag.
class HgMiniBedGraphic extends StatelessWidget {
  final HgBedVisualState state;
  final double width;
  final double height;
  final bool hasDueAlert;
  final bool onBlueprint;

  const HgMiniBedGraphic({
    super.key,
    required this.state,
    this.width = 34,
    this.height = 44,
    this.hasDueAlert = false,
    this.onBlueprint = false,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _TopDownBedPainter(
          state: state,
          hg: hg,
          hasDueAlert: hasDueAlert,
          onBlueprint: onBlueprint,
        ),
      ),
    );
  }
}

class _TopDownBedPainter extends CustomPainter {
  final HgBedVisualState state;
  final HgColors hg;
  final bool hasDueAlert;
  final bool onBlueprint;

  const _TopDownBedPainter({
    required this.state,
    required this.hg,
    required this.hasDueAlert,
    required this.onBlueprint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = (w * 0.16).clamp(3.0, 7.0);

    // Palette per bed state
    late final Color frameColor;
    late final Color mattressColor;
    late final Color pillowColor;
    late final Color blanketColor;
    late final Color foldColor;
    late final Color headboardColor;

    if (onBlueprint) {
      frameColor = const Color(0xFF5EEAD4);
      headboardColor = const Color(0xFF2DD4BF);
      mattressColor = const Color(0xFF0C3B38);
      pillowColor = const Color(0xFFF0FDFA);
      blanketColor = const Color(0xFF0D9488);
      foldColor = const Color(0xFF99F6E4);
    } else {
      switch (state) {
        case HgBedVisualState.vacant:
          frameColor = hg.vacant;
          headboardColor = hg.vacant;
          mattressColor = hg.isDark ? const Color(0xFF0C2B21) : const Color(0xFFF3FBF7);
          pillowColor = hg.isDark ? const Color(0xFF235242) : Colors.white;
          blanketColor = hg.isDark
              ? hg.vacant.withValues(alpha: 0.35)
              : hg.vacant.withValues(alpha: 0.22);
          foldColor = hg.vacant.withValues(alpha: 0.55);
        case HgBedVisualState.occupied:
          frameColor = hasDueAlert ? hg.danger : hg.occupied;
          headboardColor = hg.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
          mattressColor = hg.isDark ? const Color(0xFF0E2336) : const Color(0xFFF4FAFF);
          pillowColor = hg.isDark ? const Color(0xFF1D3E5E) : Colors.white;
          blanketColor = hasDueAlert
              ? (hg.isDark ? const Color(0xFF5C1C29) : const Color(0xFFF9D5DC))
              : (hg.isDark ? const Color(0xFF0E4B78) : const Color(0xFF0284C7));
          foldColor = hasDueAlert
              ? hg.danger.withValues(alpha: 0.5)
              : (hg.isDark ? const Color(0xFF7DD3FC) : const Color(0xFF7DD3FC));
        case HgBedVisualState.vacating:
          frameColor = hg.vacating;
          headboardColor = hg.vacating;
          mattressColor = hg.isDark ? const Color(0xFF261A09) : const Color(0xFFFFFBF2);
          pillowColor = hg.isDark ? const Color(0xFF473110) : Colors.white;
          blanketColor = hg.isDark
              ? hg.vacating.withValues(alpha: 0.42)
              : hg.vacating.withValues(alpha: 0.28);
          foldColor = hg.vacating;
        case HgBedVisualState.advanceHold:
          frameColor = hg.advanceHold;
          headboardColor = hg.advanceHold;
          mattressColor = hg.isDark ? const Color(0xFF1D1236) : const Color(0xFFFAF7FF);
          pillowColor = hg.isDark ? const Color(0xFF33205C) : Colors.white;
          blanketColor = hg.isDark
              ? const Color(0xFF4C2889)
              : const Color(0xFFD8C2FF);
          foldColor = hg.advanceHold;
      }
    }

    // 1. Bed mattress outer body
    final bodyRect = Rect.fromLTWH(1.2, h * 0.08, w - 2.4, h * 0.90);
    final bodyRRect = RRect.fromRectAndRadius(bodyRect, Radius.circular(r));
    canvas.drawRRect(bodyRRect, Paint()..color = mattressColor);

    // 2. Sculpted pillow tucked beneath headboard
    final pillowRect = Rect.fromLTWH(
      w * 0.16,
      h * 0.20,
      w * 0.68,
      h * 0.20,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillowRect, Radius.circular(r * 0.75)),
      Paint()..color = pillowColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillowRect, Radius.circular(r * 0.75)),
      Paint()
        ..color = frameColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // 3. Tailored folded duvet blanket covering lower 54% of bed
    final blanketRect = Rect.fromLTWH(
      2.0,
      h * 0.45,
      w - 4.0,
      h * 0.52,
    );
    final blanketRRect = RRect.fromRectAndCorners(
      blanketRect,
      topLeft: Radius.circular(r * 0.4),
      topRight: Radius.circular(r * 0.4),
      bottomLeft: Radius.circular(r * 0.85),
      bottomRight: Radius.circular(r * 0.85),
    );
    canvas.drawRRect(blanketRRect, Paint()..color = blanketColor);

    // 4. Crisp blanket turn-back fold stripe along top of duvet
    final foldRect = Rect.fromLTWH(
      2.2,
      h * 0.45,
      w - 4.4,
      (h * 0.085).clamp(2.5, 4.5),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(foldRect, const Radius.circular(1.5)),
      Paint()..color = foldColor,
    );

    // 5. Outer architectural bed frame border
    final framePaint = Paint()
      ..color = frameColor.withValues(alpha: onBlueprint ? 0.85 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawRRect(bodyRRect, framePaint);

    // 6. Solid architectural headboard cap along top edge
    final headboardRect = Rect.fromLTWH(
      0.5,
      0.5,
      w - 1.0,
      (h * 0.13).clamp(4.0, 6.5),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(headboardRect, Radius.circular(r * 0.6)),
      Paint()..color = headboardColor,
    );

    // 7. Tiny crimson alert dot on occupied beds with pending dues
    if (hasDueAlert && !onBlueprint) {
      canvas.drawCircle(
        Offset(w - 5, h * 0.25),
        3.2,
        Paint()..color = hg.danger,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TopDownBedPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.hasDueAlert != hasDueAlert ||
      oldDelegate.onBlueprint != onBlueprint ||
      oldDelegate.hg.isDark != hg.isDark;
}

/// Interactive tactile architectural bed tile used inside `HgRoomFloorplanCard`.
/// Combines a live top-down illustrated bed (`HgMiniBedGraphic`) with crisp
/// Outfit bed code, resident/hold details, and status indicators.
class HgBedIllustrationTile extends StatelessWidget {
  final String bedLabel;
  final HgBedVisualState visualState;
  final String statusText;
  final String? primaryLine;
  final String? secondaryLine;
  final String? alertLine;
  final String? nextBookingTag;
  final bool hasDueAlert;
  final bool isPaidDot;
  final VoidCallback onTap;

  const HgBedIllustrationTile({
    super.key,
    required this.bedLabel,
    required this.visualState,
    required this.statusText,
    this.primaryLine,
    this.secondaryLine,
    this.alertLine,
    this.nextBookingTag,
    this.hasDueAlert = false,
    this.isPaidDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;

    late final Color bg;
    late final Color border;
    late final Color accent;

    switch (visualState) {
      case HgBedVisualState.vacant:
        bg = hg.vacantSoft;
        border = hg.vacantBorder;
        accent = hg.vacant;
      case HgBedVisualState.occupied:
        bg = hg.surface;
        border = hasDueAlert ? hg.dangerBorder : hg.border;
        accent = hasDueAlert ? hg.danger : hg.occupied;
      case HgBedVisualState.vacating:
        bg = hg.vacatingSoft;
        border = hg.vacatingBorder;
        accent = hg.vacating;
      case HgBedVisualState.advanceHold:
        bg = hg.advanceHoldSoft;
        border = hg.advanceHoldBorder;
        accent = hg.advanceHold;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: border,
              width: visualState == HgBedVisualState.vacant ? 1.25 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top-down illustrated bed graphic
                  HgMiniBedGraphic(
                    state: visualState,
                    width: 32,
                    height: 42,
                    hasDueAlert: hasDueAlert,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                bedLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.display(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: visualState == HgBedVisualState.vacant
                                      ? hg.vacant
                                      : (visualState == HgBedVisualState.advanceHold
                                          ? hg.advanceHold
                                          : hg.ink),
                                  tabular: true,
                                ),
                              ),
                            ),
                            if (visualState == HgBedVisualState.occupied &&
                                (isPaidDot || hasDueAlert))
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: hasDueAlert ? hg.danger : hg.vacant,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                        if (primaryLine != null && primaryLine!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            primaryLine!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: hg.ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (secondaryLine != null && secondaryLine!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  secondaryLine!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.8,
                    color: hg.inkSecondary,
                  ),
                ),
              ],
              if (alertLine != null && alertLine!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: hasDueAlert
                        ? hg.dangerSoft
                        : (visualState == HgBedVisualState.vacating
                            ? hg.vacating.withValues(alpha: 0.14)
                            : hg.surfaceTonal),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    alertLine!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: hasDueAlert ? hg.danger : accent,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ),
              ],
              if (visualState == HgBedVisualState.vacant) ...[
                const SizedBox(height: 7),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 4.5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hg.vacant.withValues(alpha: hg.isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '+ Book Bed',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: hg.vacant,
                    ),
                  ),
                ),
              ],
              if (nextBookingTag != null && nextBookingTag!.isNotEmpty) ...[
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: hg.advanceHoldSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: hg.advanceHoldBorder),
                  ),
                  child: Text(
                    nextBookingTag!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: hg.advanceHold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
