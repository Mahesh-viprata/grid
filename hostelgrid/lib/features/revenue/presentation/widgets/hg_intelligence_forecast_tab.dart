import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../domain/hostel_intelligence_engine.dart';

/// Hostel Health Score (0-100), 30-Day Cashflow Forecast & Interactive
/// What-If Rent Yield Simulator tab inside `/revenue` (Waves D3 + F1).
class HgIntelligenceForecastTab extends StatefulWidget {
  final HostelHealthReport report;
  final bool isMasked;

  const HgIntelligenceForecastTab({
    super.key,
    required this.report,
    required this.isMasked,
  });

  @override
  State<HgIntelligenceForecastTab> createState() =>
      _HgIntelligenceForecastTabState();
}

class _HgIntelligenceForecastTabState extends State<HgIntelligenceForecastTab> {
  late double _targetOccPct;
  double _rentDelta = 0.0;

  @override
  void initState() {
    super.initState();
    _targetOccPct = math
        .max(widget.report.currentOccupancyPct.toDouble(), 90.0)
        .clamp(0.0, 100.0);
  }

  @override
  void didUpdateWidget(covariant HgIntelligenceForecastTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report.totalBeds != widget.report.totalBeds) {
      _targetOccPct = math
          .max(widget.report.currentOccupancyPct.toDouble(), 90.0)
          .clamp(0.0, 100.0);
    }
  }

  String _fmtMoney(num amount, {bool compact = false}) {
    final s = compact ? AppCurrency.compact(amount) : AppCurrency.format(amount);
    return PrivacyMaskController.money(s, masked: widget.isMasked);
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final r = widget.report;
    final sim = r.simulateYield(
      targetOccupancyPct: _targetOccPct.round(),
      rentDeltaPerBed: _rentDelta,
    );

    final scoreColor = r.overallScore >= 80
        ? hg.vacant
        : (r.overallScore >= 60 ? hg.warning : hg.danger);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        32 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        // 1. Composite Hostel Health Score Card (D3)
        _card(
          hg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 88,
                    height: 88,
                    child: CustomPaint(
                      painter: _HealthScoreArcPainter(
                        score: r.overallScore,
                        activeColor: scoreColor,
                        trackColor: hg.border,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${r.overallScore}',
                              key: const ValueKey('healthScoreValue'),
                              style: AppTheme.display(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: hg.ink,
                                tabular: true,
                              ),
                            ),
                            Text(
                              '/ 100',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: hg.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Hostel Health Score',
                              style: AppTheme.display(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: hg.ink,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: scoreColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            r.gradeLabel,
                            style: AppTheme.display(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: scoreColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Computed on-device from occupancy, rent velocity, deposit safety, and open tickets.',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: hg.inkSecondary,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...r.pillars.map((p) {
                final c = p.score >= 80
                    ? hg.vacant
                    : (p.score >= 55 ? hg.warning : hg.danger);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.label,
                              style: AppTheme.display(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: hg.ink,
                              ),
                            ),
                          ),
                          Text(
                            p.detail,
                            style: TextStyle(
                              fontSize: 11,
                              color: hg.inkSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${p.score}%',
                            style: AppTheme.display(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: c,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (p.score / 100.0).clamp(0.0, 1.0),
                          minHeight: 6.5,
                          backgroundColor: hg.surfaceTonal,
                          valueColor: AlwaysStoppedAnimation<Color>(c),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. 30-Day Cashflow Forecast Card (D3)
        _card(
          hg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_graph_rounded, size: 19, color: hg.brand),
                  const SizedBox(width: 8),
                  Text(
                    '30-Day Cashflow Forecast',
                    style: AppTheme.display(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: hg.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: hg.brandSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Projected Next 30 Days Rent',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: hg.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _fmtMoney(r.projectedNext30dRent),
                            key: const ValueKey('projectedNext30dValue'),
                            style: AppTheme.display(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: hg.brand,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Vacant Upside',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: hg.inkSecondary,
                          ),
                        ),
                        Text(
                          '+${_fmtMoney(r.vacantBedMonthlyUpside, compact: true)}/mo',
                          style: AppTheme.display(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: hg.vacant,
                            tabular: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _miniStat(
                    hg,
                    label: 'Active Base',
                    value: _fmtMoney(r.activeRecurringMonthly, compact: true),
                    accent: hg.ink,
                  ),
                  const SizedBox(width: 8),
                  _miniStat(
                    hg,
                    label: 'Exit Risk',
                    value: '-${_fmtMoney(r.scheduledExitLoss, compact: true)}',
                    accent: r.scheduledExitLoss > 0 ? hg.danger : hg.vacant,
                  ),
                  const SizedBox(width: 8),
                  _miniStat(
                    hg,
                    label: 'Hold Arrivals',
                    value: '+${_fmtMoney(r.scheduledHoldGain, compact: true)}',
                    accent: hg.advanceHold,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Interactive What-If Rent Yield & Occupancy Simulator (F1)
        _card(
          hg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, size: 19, color: hg.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'What-If Yield Simulator',
                      key: const ValueKey('yieldSimulatorTitle'),
                      style: AppTheme.display(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _targetOccPct = r.currentOccupancyPct.toDouble();
                        _rentDelta = 0.0;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: Text(
                        'Reset',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: hg.brand,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Target Occupancy Slider
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Target Occupancy',
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        color: hg.inkSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${sim.targetOccupancyPct}% (${sim.targetFilledBeds}/${r.totalBeds} beds)',
                    style: AppTheme.display(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: hg.brand,
                      tabular: true,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: hg.brand,
                  thumbColor: hg.brand,
                  inactiveTrackColor: hg.border,
                  trackHeight: 4,
                ),
                child: Slider(
                  key: const ValueKey('simOccupancySlider'),
                  value: _targetOccPct.clamp(0.0, 100.0),
                  min: 0,
                  max: 100,
                  divisions: 20,
                  onChanged: (v) => setState(() => _targetOccPct = v),
                ),
              ),

              // Rent Revision Slider
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Monthly Rent Adjustment',
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        color: hg.inkSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${_rentDelta >= 0 ? "+" : ""}${AppCurrency.format(_rentDelta)}/bed',
                    style: AppTheme.display(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: _rentDelta >= 0 ? hg.vacant : hg.danger,
                      tabular: true,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: hg.vacant,
                  thumbColor: hg.vacant,
                  inactiveTrackColor: hg.border,
                  trackHeight: 4,
                ),
                child: Slider(
                  key: const ValueKey('simRentSlider'),
                  value: _rentDelta.clamp(-500.0, 1500.0),
                  min: -500,
                  max: 1500,
                  divisions: 20,
                  onChanged: (v) => setState(() => _rentDelta = v),
                ),
              ),
              const SizedBox(height: 6),

              // Live Projected Delta Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: hg.surfaceTonal,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: hg.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Simulated Monthly',
                            style: TextStyle(
                              fontSize: 11,
                              color: hg.inkSecondary,
                            ),
                          ),
                          Text(
                            _fmtMoney(sim.projectedMonthly),
                            style: AppTheme.display(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: hg.ink,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${sim.monthlyGain >= 0 ? "+" : ""}${_fmtMoney(sim.monthlyGain, compact: true)} / mo',
                          style: AppTheme.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: sim.monthlyGain >= 0 ? hg.vacant : hg.danger,
                            tabular: true,
                          ),
                        ),
                        Text(
                          '${sim.annualGain >= 0 ? "+" : ""}${_fmtMoney(sim.annualGain, compact: true)} / year',
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: hg.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 4. Priority Actions
        if (r.actions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _card(
            hg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Priority Actions',
                  style: AppTheme.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: hg.ink,
                  ),
                ),
                const SizedBox(height: 10),
                ...r.actions.map((a) {
                  final accent = a.severity == 'high'
                      ? hg.danger
                      : (a.severity == 'positive' ? hg.vacant : hg.warning);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (a.route == '/dues' || a.route == '/incidents') {
                          context.go(a.route);
                        } else {
                          context.push(a.route);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: hg.surfaceTonal,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: hg.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.title,
                                    style: AppTheme.display(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: hg.ink,
                                    ),
                                  ),
                                  Text(
                                    a.subtitle,
                                    style: TextStyle(
                                      fontSize: 11.2,
                                      color: hg.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              HgIcons.caretRight,
                              size: 16,
                              color: hg.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _card(HgColors hg, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hg.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: hg.border),
      ),
      child: child,
    );
  }

  Widget _miniStat(
    HgColors hg, {
    required String label,
    required String value,
    required Color accent,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: hg.surfaceTonal,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: hg.inkSecondary),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: AppTheme.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  tabular: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthScoreArcPainter extends CustomPainter {
  final int score;
  final Color activeColor;
  final Color trackColor;

  const _HealthScoreArcPainter({
    required this.score,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 6;
    const startAngle = math.pi * 0.78;
    const totalSweep = math.pi * 1.44;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.5
      ..strokeCap = StrokeCap.round;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.5
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);
    canvas.drawArc(
      rect,
      startAngle,
      totalSweep * (score.clamp(0, 100) / 100.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HealthScoreArcPainter oldDelegate) =>
      oldDelegate.score != score || oldDelegate.activeColor != activeColor;
}
