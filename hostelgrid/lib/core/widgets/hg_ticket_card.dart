import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'hg_bed_illustration_tile.dart';

/// Interactive Live Radial Progress Donut Gauge for HostelGrid Cockpit Headers
/// (Dues `PAID` collection rate & Incident Diary `DONE` resolution rate).
class HgCollectionDonutGauge extends StatelessWidget {
  final int paidCount;
  final int totalCount;
  final double size;
  final String subLabel;
  final VoidCallback? onTap;

  const HgCollectionDonutGauge({
    super.key,
    required this.paidCount,
    required this.totalCount,
    this.size = 74,
    this.subLabel = 'PAID',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = totalCount <= 0 ? 1.0 : (paidCount / totalCount).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    final ring = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _CollectionDonutPainter(ratio: ratio),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct%',
                style: AppTheme.display(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  tabular: true,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                subLabel,
                style: const TextStyle(
                  fontSize: 8.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Color(0xFF99F6E4),
                ),
              ),
              if (totalCount > 0) ...[
                const SizedBox(height: 1),
                Text(
                  '$paidCount/$totalCount',
                  style: TextStyle(
                    fontSize: 8.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.72),
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (onTap == null) return ring;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        customBorder: const CircleBorder(),
        child: ring,
      ),
    );
  }
}

class _CollectionDonutPainter extends CustomPainter {
  final double ratio;
  const _CollectionDonutPainter({required this.ratio});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeW = 5.6;
    final radius = (size.shortestSide - strokeW) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle frosted cockpit disc + inner dial rim
    canvas.drawCircle(
      center,
      radius - strokeW * 0.72,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );
    canvas.drawCircle(
      center,
      radius - strokeW * 0.72,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Base ring track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    const start = -math.pi / 2;
    final paidSweep = (2 * math.pi * ratio).clamp(0.0, 2 * math.pi);
    final unpaidSweep = (2 * math.pi - paidSweep).clamp(0.0, 2 * math.pi);

    // Outstanding rose-coral arc
    if (unpaidSweep > 0.08) {
      canvas.drawArc(
        rect,
        start + paidSweep + 0.09,
        (unpaidSweep - 0.18).clamp(0.04, 2 * math.pi),
        false,
        Paint()
          ..color = const Color(0xFFFDA4AF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
    }

    // Paid aquamarine glow arc
    if (paidSweep > 0.06) {
      canvas.drawArc(
        rect,
        start,
        (paidSweep - (unpaidSweep > 0.08 ? 0.09 : 0.0)).clamp(0.06, 2 * math.pi),
        false,
        Paint()
          ..shader = const SweepGradient(
            startAngle: start,
            endAngle: start + 2 * math.pi,
            colors: [Color(0xFF5EEAD4), Color(0xFF99F6E4), Color(0xFF34D399)],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CollectionDonutPainter oldDelegate) =>
      oldDelegate.ratio != ratio;
}

/// Bespoke Hostel / PG Illustrated Mini-Room Bed Emblem & Metallic Door Plaque.
/// Features a subtle architectural floorplan grid, live status corner beacon,
/// top-down illustrated hostel bed (`HgMiniBedGraphic`), and glossy metallic room tag.
class HgHostelBedPassBadge extends StatelessWidget {
  final String roomNumber;
  final String bedLabel;
  final bool isPaid;
  final bool isRefund;
  final bool isPtp;
  final bool isBreachOrOverdue;

  const HgHostelBedPassBadge({
    super.key,
    required this.roomNumber,
    required this.bedLabel,
    required this.isPaid,
    this.isRefund = false,
    this.isPtp = false,
    this.isBreachOrOverdue = false,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;

    final bedState = isPaid
        ? (isRefund ? HgBedVisualState.vacating : HgBedVisualState.vacant)
        : isPtp
            ? HgBedVisualState.vacating
            : HgBedVisualState.occupied;

    final tileBg = isPaid
        ? (isRefund
            ? (hg.isDark ? const Color(0xFF241B0E) : const Color(0xFFFFFBEB))
            : (hg.isDark ? const Color(0xFF0C241D) : const Color(0xFFECFDF5)))
        : isBreachOrOverdue
            ? (hg.isDark ? const Color(0xFF211218) : const Color(0xFFFFF6F8))
            : isPtp
                ? (hg.isDark ? const Color(0xFF241B0E) : const Color(0xFFFFFBEB))
                : (hg.isDark ? const Color(0xFF0E2326) : const Color(0xFFEDF9F7));

    final accent = isPaid
        ? (isRefund ? hg.warning : hg.vacant)
        : isBreachOrOverdue
            ? hg.danger
            : isPtp
                ? hg.warning
                : hg.brand;

    final plaqueColors = isPaid
        ? (isRefund
            ? const [Color(0xFFB45309), Color(0xFFD97706)]
            : const [Color(0xFF059669), Color(0xFF10B981)])
        : isBreachOrOverdue
            ? (hg.isDark
                ? const [Color(0xFF0D4E49), Color(0xFF0F7F75)]
                : const [Color(0xFF0A5E57), Color(0xFF0E8A7F)])
            : isPtp
                ? const [Color(0xFFB45309), Color(0xFFD97706)]
                : const [Color(0xFF0B6E66), Color(0xFF0FA396)];

    final cleanBed = bedLabel.trim();
    final doorTag = cleanBed.startsWith(roomNumber)
        ? cleanBed
        : '$roomNumber-$cleanBed';

    return Container(
      width: 60,
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: hg.isDark ? 0.36 : 0.24),
          width: 1,
        ),
        boxShadow: hg.isDark
            ? null
            : [
                BoxShadow(
                  color: accent.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              // Subtle architectural room drafting grid behind the illustrated bed
              Positioned.fill(
                child: CustomPaint(
                  painter: _MiniRoomGridPainter(
                    lineColor: accent.withValues(alpha: hg.isDark ? 0.10 : 0.08),
                  ),
                ),
              ),
              // Top-down illustrated hostel bed
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 7, 6, 5),
                child: Center(
                  child: HgMiniBedGraphic(
                    state: bedState,
                    width: 28,
                    height: 36,
                    hasDueAlert: isBreachOrOverdue && !isPaid,
                  ),
                ),
              ),
              // Crisp live status beacon dot in top-right corner of mini-room
              Positioned(
                top: 5,
                right: 5,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: tileBg, width: 1.2),
                  ),
                ),
              ),
            ],
          ),
          // Metallic Stamped Room-Door Plaque with top specular sheen
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: plaqueColors,
              ),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.22), width: 0.7),
              ),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                doorTag,
                maxLines: 1,
                style: AppTheme.display(
                  fontSize: 9.8,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  tabular: true,
                  letterSpacing: 0.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniRoomGridPainter extends CustomPainter {
  final Color lineColor;
  const _MiniRoomGridPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.65;
    const step = 12.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniRoomGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}

/// Bespoke Hostel / PG Mini-Room Operations Emblem (`60x66`) for Incident Diary cards.
/// Pairs the architectural room drafting grid + live status corner beacon +
/// Phosphor Duotone category/gavel icon + specular metallic Room Door Plaque (`402`, `502`).
class HgRoomOpsBadge extends StatelessWidget {
  final PhosphorDuotoneIconData icon;
  final String roomCode;
  final Color accent;
  final Color tileBackground;
  final List<Color> plaqueColors;

  const HgRoomOpsBadge({
    super.key,
    required this.icon,
    required this.roomCode,
    required this.accent,
    required this.tileBackground,
    required this.plaqueColors,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final tag = roomCode.trim().isEmpty ? 'GEN' : roomCode.trim();

    return Container(
      width: 60,
      decoration: BoxDecoration(
        color: tileBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: hg.isDark ? 0.36 : 0.24),
          width: 1,
        ),
        boxShadow: hg.isDark
            ? null
            : [
                BoxShadow(
                  color: accent.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _MiniRoomGridPainter(
                    lineColor: accent.withValues(alpha: hg.isDark ? 0.11 : 0.085),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
                child: Center(
                  child: PhosphorIcon(
                    icon,
                    size: 23,
                    color: accent,
                    duotoneSecondaryOpacity: 0.28,
                  ),
                ),
              ),
              Positioned(
                top: 5,
                right: 5,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: tileBackground, width: 1.2),
                  ),
                ),
              ),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: plaqueColors,
              ),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.22), width: 0.7),
              ),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tag,
                maxLines: 1,
                style: AppTheme.display(
                  fontSize: 9.8,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  tabular: true,
                  letterSpacing: 0.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Boutique Hotel Split-Flap Mechanical KPI Counter Tile (`58x56`).
/// Renders a dual-tone upper/lower flap surface with a precision horizontal
/// mechanical hinge line and twin edge hinge cutouts — giving overdue days,
/// PTP dates, and PAID seals tactile character instead of flat squares.
class HgSplitFlapBadge extends StatelessWidget {
  final String mainText;
  final String subText;
  final Color foreground;
  final Color topFlapColor;
  final Color bottomFlapColor;
  final Color borderColor;
  final double mainFontSize;

  const HgSplitFlapBadge({
    super.key,
    required this.mainText,
    required this.subText,
    required this.foreground,
    required this.topFlapColor,
    required this.bottomFlapColor,
    required this.borderColor,
    this.mainFontSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Container(
      width: 58,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: hg.isDark
            ? null
            : [
                BoxShadow(
                  color: foreground.withValues(alpha: 0.10),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _SplitFlapPainter(
          topColor: topFlapColor,
          bottomColor: bottomFlapColor,
          hingeColor: foreground.withValues(alpha: hg.isDark ? 0.22 : 0.14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Text(
                  mainText,
                  style: AppTheme.display(
                    fontSize: mainFontSize,
                    fontWeight: FontWeight.w800,
                    color: foreground,
                    tabular: true,
                    height: 1.02,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  subText,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 8.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.55,
                    color: foreground.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplitFlapPainter extends CustomPainter {
  final Color topColor;
  final Color bottomColor;
  final Color hingeColor;

  const _SplitFlapPainter({
    required this.topColor,
    required this.bottomColor,
    required this.hingeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.56;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, midY), Paint()..color = topColor);
    canvas.drawRect(
      Rect.fromLTWH(0, midY, size.width, size.height - midY),
      Paint()..color = bottomColor,
    );

    // Subtle mechanical split-flap hinge line + tiny side hinge pins
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = hingeColor
        ..strokeWidth = 0.85,
    );
    final pinPaint = Paint()..color = hingeColor.withValues(alpha: 0.55);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, midY - 3, 2.5, 6), const Radius.circular(1)),
      pinPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width - 2.5, midY - 3, 2.5, 6),
        const Radius.circular(1),
      ),
      pinPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SplitFlapPainter oldDelegate) =>
      oldDelegate.topColor != topColor ||
      oldDelegate.bottomColor != bottomColor ||
      oldDelegate.hingeColor != hingeColor;
}

/// Whisper-subtle circular embossed "SETTLED" / "REFUNDED" hotel-folio watermark
/// painted quietly in the corner of Paid Bento stages for tactile authenticity.
class HgPaidSealPainter extends CustomPainter {
  final Color color;
  const HgPaidSealPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 24, size.height * 0.52);
    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawCircle(center, 22, ringPaint);
    canvas.drawCircle(
      center,
      17,
      Paint()
        ..color = color.withValues(alpha: color.a * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Minimalist vector checkmark inside seal
    final check = Path()
      ..moveTo(center.dx - 7, center.dy + 0.5)
      ..lineTo(center.dx - 2, center.dy + 5.5)
      ..lineTo(center.dx + 8, center.dy - 5.5);
    canvas.drawPath(
      check,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant HgPaidSealPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Interactive CRED / Apple-Pay-inspired Tactile Slide-or-Tap Collect Capsule.
///
/// - **Physics slide:** drag the elevated white metallic puck past 58% to morph
///   the track to radiant emerald, show a latch checkmark + "Release to Collect",
///   and trigger `onCollect()` with haptic impact.
/// - **Instant 1-tap:** tapping anywhere on the pill immediately triggers `onCollect()`.
class HgSlideToCollect extends StatefulWidget {
  final Key? buttonKey;
  final String label;
  final VoidCallback onCollect;
  final double height;
  final IconData icon;
  final List<Color>? lightGradient;
  final List<Color>? darkGradient;

  const HgSlideToCollect({
    super.key,
    this.buttonKey,
    this.label = 'Collect',
    required this.onCollect,
    this.height = 46,
    this.icon = Icons.payments_outlined,
    this.lightGradient,
    this.darkGradient,
  });

  @override
  State<HgSlideToCollect> createState() => _HgSlideToCollectState();
}

class _HgSlideToCollectState extends State<HgSlideToCollect> {
  double _dragFraction = 0.0;
  bool _isDragging = false;
  bool _latchedHapticFired = false;

  void _trigger() {
    HapticFeedback.mediumImpact();
    widget.onCollect();
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final puckSize = widget.height - 8;
    final isLatched = _dragFraction >= 0.58;
    final activeColors = isLatched
        ? const [Color(0xFF059669), Color(0xFF10B981)]
        : (hg.isDark
            ? (widget.darkGradient ?? const [Color(0xFF14B8A6), Color(0xFF2DD4BF)])
            : (widget.lightGradient ?? const [Color(0xFF0B6E66), Color(0xFF0FA396)]));
    final labelColor = isLatched
        ? Colors.white
        : (activeColors.first.computeLuminance() > 0.34 ? const Color(0xFF06211F) : Colors.white);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel = (constraints.maxWidth - puckSize - 8).clamp(24.0, 400.0);
        final puckOffset = 4.0 + (_dragFraction * maxTravel);

        return GestureDetector(
          key: widget.buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: _trigger,
          onHorizontalDragStart: (_) {
            HapticFeedback.selectionClick();
            _latchedHapticFired = false;
            setState(() => _isDragging = true);
          },
          onHorizontalDragUpdate: (details) {
            final next = (_dragFraction + (details.delta.dx / maxTravel)).clamp(0.0, 1.0);
            if (next >= 0.58 && !_latchedHapticFired) {
              _latchedHapticFired = true;
              HapticFeedback.lightImpact();
            } else if (next < 0.52) {
              _latchedHapticFired = false;
            }
            setState(() => _dragFraction = next);
          },
          onHorizontalDragEnd: (_) {
            final shouldTrigger = _dragFraction >= 0.58;
            setState(() {
              _isDragging = false;
              _dragFraction = 0.0;
            });
            if (shouldTrigger) {
              _trigger();
            }
          },
          onHorizontalDragCancel: () {
            setState(() {
              _isDragging = false;
              _dragFraction = 0.0;
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: activeColors,
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: activeColors.last.withValues(alpha: hg.isDark ? 0.28 : 0.34),
                  blurRadius: 13,
                  spreadRadius: -2,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Subtle top metallic specular highlight rim
                Positioned(
                  top: 0,
                  left: 12,
                  right: 12,
                  child: Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),

                // Dynamic drag wake glow behind thumb puck
                if (_dragFraction > 0.02)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: puckOffset + puckSize * 0.65,
                    child: Container(
                      color: Colors.white.withValues(alpha: hg.isDark ? 0.22 : 0.18),
                    ),
                  ),

                // Center-Right Label + Stepped Optical Flow Chevrons
                Padding(
                  padding: EdgeInsets.only(left: puckSize + 8, right: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isLatched ? 'Release' : widget.label,
                            style: AppTheme.display(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: labelColor,
                              letterSpacing: 0.15,
                            ),
                          ),
                        ),
                      ),
                      if (!isLatched && constraints.maxWidth >= 132) ...[
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 23,
                          height: 14,
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              Positioned(
                                left: 0,
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 13.5,
                                  color: labelColor.withValues(alpha: 0.38),
                                ),
                              ),
                              Positioned(
                                left: 5,
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 13.5,
                                  color: labelColor.withValues(alpha: 0.65),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 13.5,
                                  color: labelColor.withValues(alpha: 0.92),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Tactile Elevated Metallic Thumb Puck
                AnimatedPositioned(
                  duration: _isDragging
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  left: puckOffset,
                  top: 4,
                  child: Container(
                    width: puckSize,
                    height: puckSize,
                    decoration: BoxDecoration(
                      color: hg.isDark ? const Color(0xFF06211F) : Colors.white,
                      borderRadius: BorderRadius.circular(11.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2E000000),
                          blurRadius: 7,
                          offset: Offset(0, 2.5),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      isLatched ? Icons.check_rounded : widget.icon,
                      size: 18,
                      color: isLatched
                          ? const Color(0xFF10B981)
                          : (hg.isDark ? activeColors.last : activeColors.first),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Signature HostelGrid perforated pass card (preserved for backwards-compatible callers & tests).
class HgTicketCard extends StatelessWidget {
  final Widget? headerChild;
  final Gradient? headerGradient;
  final Color? headerDividerColor;
  final CustomPainter? headerPainter;
  final Widget topChild;
  final Widget bottomChild;
  final Color? accentColor;
  final Color? borderColor;
  final Color? stubColor;
  final EdgeInsetsGeometry headerPadding;
  final EdgeInsetsGeometry topPadding;
  final EdgeInsetsGeometry bottomPadding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;

  const HgTicketCard({
    super.key,
    this.headerChild,
    this.headerGradient,
    this.headerDividerColor,
    this.headerPainter,
    required this.topChild,
    required this.bottomChild,
    this.accentColor,
    this.borderColor,
    this.stubColor,
    this.headerPadding = const EdgeInsets.fromLTRB(14, 9.5, 11, 9.5),
    this.topPadding = const EdgeInsets.fromLTRB(15, 13, 15, 12),
    this.bottomPadding = const EdgeInsets.fromLTRB(14, 10, 14, 13),
    this.margin,
    this.borderRadius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final bColor = borderColor ?? hg.border;
    final resolvedStubColor = stubColor ??
        (hg.isDark ? const Color(0xFF0B161A) : const Color(0xFFF0F7F6));
    final bodySurface = hg.isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF112024), Color(0xFF0E1A1E)],
          )
        : null;

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: hg.surface,
        gradient: bodySurface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: bColor, width: 1),
        boxShadow: hg.isDark
            ? const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 20,
                  offset: Offset(0, 9),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x140A3D37),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: Offset(0, 9),
                ),
                BoxShadow(
                  color: Color(0x07000000),
                  blurRadius: 5,
                  offset: Offset(0, 1.5),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (headerChild != null)
            ClipRect(
              child: CustomPaint(
                foregroundPainter: headerPainter,
                child: Container(
                  padding: headerPadding,
                  decoration: BoxDecoration(
                    gradient: headerGradient,
                    color: headerGradient == null ? hg.surfaceTonal : null,
                    border: headerDividerColor == null
                        ? null
                        : Border(
                            bottom: BorderSide(color: headerDividerColor!, width: 1),
                          ),
                  ),
                  child: headerChild,
                ),
              ),
            ),
          Container(
            decoration: accentColor == null
                ? null
                : BoxDecoration(
                    border: Border(
                      left: BorderSide(color: accentColor!, width: 3.5),
                    ),
                  ),
            padding: topPadding,
            child: topChild,
          ),
          SizedBox(
            height: 18,
            width: double.infinity,
            child: CustomPaint(
              painter: _TicketPerforationPainter(
                topFillColor: hg.isDark ? const Color(0xFF0E1A1E) : hg.surface,
                bottomFillColor: resolvedStubColor,
                notchColor: hg.canvas,
                borderColor: bColor,
                dashColor: hg.borderStrong.withValues(alpha: hg.isDark ? 0.62 : 0.85),
                isDark: hg.isDark,
              ),
            ),
          ),
          Container(
            color: resolvedStubColor,
            padding: bottomPadding,
            child: bottomChild,
          ),
        ],
      ),
    );
  }
}

/// Architectural Hostel / PG Smart-Keycard subtle background texture.
class HgKeycardHeaderPainter extends CustomPainter {
  final Color lineColor;
  final Color waveColor;

  const HgKeycardHeaderPainter({
    required this.lineColor,
    required this.waveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.7;
    const step = 22.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    final wavePaint = Paint()
      ..color = waveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    final origin = Offset(size.width - 26, size.height * 0.52);
    for (final r in const [18.0, 29.0, 40.0]) {
      final rect = Rect.fromCircle(center: origin, radius: r);
      canvas.drawArc(rect, math.pi * 0.68, math.pi * 0.64, false, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant HgKeycardHeaderPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.waveColor != waveColor;
}

class _TicketPerforationPainter extends CustomPainter {
  final Color topFillColor;
  final Color bottomFillColor;
  final Color notchColor;
  final Color borderColor;
  final Color dashColor;
  final bool isDark;

  const _TicketPerforationPainter({
    required this.topFillColor,
    required this.bottomFillColor,
    required this.notchColor,
    required this.borderColor,
    required this.dashColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    const radius = 8.5;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, midY),
      Paint()..color = topFillColor,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, midY, size.width, size.height - midY),
      Paint()..color = bottomFillColor,
    );

    final lipRect = Rect.fromLTWH(0, midY, size.width, 4.5);
    final lipPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: isDark ? 0.24 : 0.045),
          Colors.transparent,
        ],
      ).createShader(lipRect);
    canvas.drawRect(lipRect, lipPaint);

    final dashPaint = Paint()
      ..color = dashColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    double x = radius + 7;
    const dashW = 5.5;
    const gapW = 5.5;
    while (x < size.width - radius - 7) {
      final end = (x + dashW).clamp(0.0, size.width - radius - 7);
      canvas.drawLine(Offset(x, midY), Offset(end, midY), dashPaint);
      x += dashW + gapW;
    }

    final notchFill = Paint()..color = notchColor;
    final notchStroke = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05;

    final leftRect = Rect.fromCircle(center: Offset(0, midY), radius: radius);
    canvas.drawArc(leftRect, -math.pi / 2, math.pi, true, notchFill);
    canvas.drawArc(leftRect, -math.pi / 2, math.pi, false, notchStroke);

    final rightRect = Rect.fromCircle(center: Offset(size.width, midY), radius: radius);
    canvas.drawArc(rightRect, math.pi / 2, math.pi, true, notchFill);
    canvas.drawArc(rightRect, math.pi / 2, math.pi, false, notchStroke);
  }

  @override
  bool shouldRepaint(covariant _TicketPerforationPainter oldDelegate) =>
      oldDelegate.topFillColor != topFillColor ||
      oldDelegate.bottomFillColor != bottomFillColor ||
      oldDelegate.notchColor != notchColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.dashColor != dashColor ||
      oldDelegate.isDark != isDark;
}

/// Precision 24-segment gradient micro-pill Security Deposit vs Unpaid Dues Vault Meter.
class HgDepositVaultMeter extends StatelessWidget {
  final double deposit;
  final double duesAmount;
  final Color coveredColor;
  final Color exposureColor;
  final Color inactiveColor;
  final int segments;

  const HgDepositVaultMeter({
    super.key,
    required this.deposit,
    required this.duesAmount,
    required this.coveredColor,
    required this.exposureColor,
    required this.inactiveColor,
    this.segments = 24,
  });

  @override
  Widget build(BuildContext context) {
    final total = (deposit + duesAmount).clamp(1.0, double.infinity);
    final coveredRatio = (deposit / total).clamp(0.08, 0.92);
    return SizedBox(
      height: 9,
      width: double.infinity,
      child: CustomPaint(
        painter: _DepositVaultMeterPainter(
          coveredRatio: coveredRatio,
          coveredColor: coveredColor,
          exposureColor: exposureColor,
          inactiveColor: inactiveColor,
          segments: segments,
        ),
      ),
    );
  }
}

class _DepositVaultMeterPainter extends CustomPainter {
  final double coveredRatio;
  final Color coveredColor;
  final Color exposureColor;
  final Color inactiveColor;
  final int segments;

  const _DepositVaultMeterPainter({
    required this.coveredRatio,
    required this.coveredColor,
    required this.exposureColor,
    required this.inactiveColor,
    required this.segments,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.8;
    final segW = ((size.width - gap * (segments - 1)) / segments).clamp(2.5, 16.0);
    final coveredCount = (segments * coveredRatio).round().clamp(2, segments - 2);

    for (int i = 0; i < segments; i++) {
      final left = i * (segW + gap);
      final isCovered = i < coveredCount;
      final isBoundary = i == coveredCount;

      late final Color segColor;
      if (isCovered) {
        final t = coveredCount <= 1 ? 1.0 : i / (coveredCount - 1);
        segColor = Color.lerp(coveredColor, const Color(0xFF14B8A6), t * 0.65)!;
      } else if (isBoundary) {
        segColor = inactiveColor;
      } else {
        final expIdx = i - coveredCount - 1;
        final expTotal = (segments - coveredCount - 1).clamp(1, segments);
        final t = (expIdx / expTotal).clamp(0.0, 1.0);
        segColor = Color.lerp(const Color(0xFFFB7185), exposureColor, 0.35 + t * 0.65)!;
      }

      final top = isBoundary ? 2.0 : 0.4;
      final bottom = isBoundary ? size.height - 2.0 : size.height - 0.4;
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, top, left + segW, bottom),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rrect, Paint()..color = segColor);
    }
  }

  @override
  bool shouldRepaint(covariant _DepositVaultMeterPainter oldDelegate) =>
      oldDelegate.coveredRatio != coveredRatio ||
      oldDelegate.coveredColor != coveredColor ||
      oldDelegate.exposureColor != exposureColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.segments != segments;
}

/// Custom-painted radial risk/status gauge ring wrapping a resident monogram.
class HgDueRiskRing extends StatelessWidget {
  final String monogram;
  final double progress;
  final Color color;
  final Color secondaryColor;
  final Color trackColor;
  final Color fillColor;
  final Color inkColor;
  final double size;
  final IconData? cornerBadgeIcon;
  final Color? cornerBadgeBg;

  const HgDueRiskRing({
    super.key,
    required this.monogram,
    required this.progress,
    required this.color,
    required this.secondaryColor,
    required this.trackColor,
    required this.fillColor,
    required this.inkColor,
    this.size = 48,
    this.cornerBadgeIcon,
    this.cornerBadgeBg,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _DueRiskRingPainter(
              progress: progress.clamp(0.08, 1.0),
              color: color,
              secondaryColor: secondaryColor,
              trackColor: trackColor,
              fillColor: fillColor,
            ),
          ),
          Text(
            monogram,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: size * 0.36,
              fontWeight: FontWeight.w800,
              color: inkColor,
              height: 1.0,
            ),
          ),
          if (cornerBadgeIcon != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: cornerBadgeBg ?? color,
                  shape: BoxShape.circle,
                  border: Border.all(color: hg.surface, width: 2),
                ),
                alignment: Alignment.center,
                child: Icon(cornerBadgeIcon, size: 10.5, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

class _DueRiskRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color secondaryColor;
  final Color trackColor;
  final Color fillColor;

  const _DueRiskRingPainter({
    required this.progress,
    required this.color,
    required this.secondaryColor,
    required this.trackColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeW = 3.2;
    final radius = (size.shortestSide - strokeW) / 2;

    canvas.drawCircle(
      center,
      radius - strokeW * 0.9,
      Paint()..color = fillColor,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress;
    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: -math.pi / 2 + 2 * math.pi,
        colors: [color, secondaryColor, color],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweep, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _DueRiskRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor;
}
