import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/widgets/hg_animated_counter.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../domain/hostel_intelligence_engine.dart';
import '../../domain/monthly_revenue_engine.dart';
import '../widgets/hg_intelligence_forecast_tab.dart';

/// Monthly Revenue & Collection Ledger (B2 — explicitly specified in VISION.md).
/// 100% offline SQLite analytics: 6-month Collected vs. Pending bar chart,
/// Cash vs. UPI mix ring, Floor-wise yield leaderboard, and monthly ledger rows.
class MonthlyRevenuePage extends StatefulWidget {
  const MonthlyRevenuePage({super.key});

  @override
  State<MonthlyRevenuePage> createState() => _MonthlyRevenuePageState();
}

class _MonthlyRevenuePageState extends State<MonthlyRevenuePage> {
  bool _isLoading = true;
  RevenueLedgerReport? _report;
  HostelHealthReport? _healthReport;
  String? _selectedMonthKey;
  String _propertyName = 'Hostel';
  int _activeTab = 0; // 0 = Ledger, 1 = Health & Forecast

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final dues = await db.getDues();
      final rooms = await db.getRooms();
      final beds = await db.getBeds();
      final residents = await db.getResidents();
      final userLogs = await db.getUserLogs();
      final incidents = await db.getIncidents();
      final props = await db.getProperties();
      final now = db.now();
      final report = MonthlyRevenueEngine.compute(
        dues: dues,
        rooms: rooms,
        today: now,
      );
      final health = HostelIntelligenceEngine.compute(
        rooms: rooms,
        beds: beds,
        residents: residents,
        dues: dues,
        userLogs: userLogs,
        incidents: incidents,
        revenueReport: report,
        today: now,
      );
      if (!mounted) return;
      setState(() {
        _propertyName = props.isNotEmpty
            ? (props.first['name'] as String? ?? 'Hostel')
            : 'Hostel';
        _report = report;
        _healthReport = health;
        _selectedMonthKey =
            _selectedMonthKey != null &&
                report.months.any((m) => m.monthKey == _selectedMonthKey)
            ? _selectedMonthKey
            : report.defaultMonthKey;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  MonthlyRevenueSummary? get _activeMonth {
    final rep = _report;
    if (rep == null || rep.months.isEmpty) return null;
    for (final m in rep.months) {
      if (m.monthKey == _selectedMonthKey) return m;
    }
    return rep.months.last;
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final topInset = MediaQuery.of(context).padding.top;
    final active = _activeMonth;
    final months = _report?.months ?? const <MonthlyRevenueSummary>[];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: hg.canvas,
        body: ValueListenableBuilder<bool>(
          valueListenable: PrivacyMaskController.isMasked,
          builder: (context, isMasked, _) => Column(
          children: [
            // Full-Bleed Vibrant Modern Teal Revenue Command Header
            HgHeroCard(
              fullBleedTop: true,
              borderRadius: 26,
              padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Material(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              Icons.arrow_back_rounded,
                              size: 20,
                              color: hg.heroInk,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Monthly Revenue',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.display(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: hg.heroInk,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              _propertyName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: hg.heroInkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: _loadData,
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              Icons.refresh_rounded,
                              size: 18,
                              color: hg.heroInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (active != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${active.fullLabel} Collected',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: hg.heroInkMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: isMasked
                                    ? Text(
                                        '₹•••••',
                                        style: AppTheme.display(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          color: hg.heroInk,
                                          tabular: true,
                                          letterSpacing: -0.7,
                                        ),
                                      )
                                    : HgAnimatedCounter(
                                        value: active.collected,
                                        isCurrency: true,
                                        style: AppTheme.display(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          color: hg.heroInk,
                                          tabular: true,
                                          letterSpacing: -0.7,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: [
                                  _heroMetaChip(
                                    'Billed ${AppCurrency.compact(active.billed)}',
                                    const Color(0xFF5EEAD4),
                                  ),
                                  _heroMetaChip(
                                    'Pending ${AppCurrency.compact(active.pending)}',
                                    active.pending > 0
                                        ? const Color(0xFFFDA4AF)
                                        : const Color(0xFF6EE7B7),
                                  ),
                                  if (active.discounts > 0)
                                    _heroMetaChip(
                                      'Disc ${AppCurrency.compact(active.discounts)}',
                                      const Color(0xFFFCD34D),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        HgCollectionDonutGauge(
                          paidCount: active.paidCount,
                          totalCount: active.paidCount + active.unpaidCount,
                          size: 72,
                          subLabel: 'COLL',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Segmented Tab Switcher (Ledger | Health & Forecast)
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          _heroTabBtn(
                            key: const ValueKey('revTabLedger'),
                            label: 'Monthly Ledger',
                            selected: _activeTab == 0,
                            onTap: () => setState(() => _activeTab = 0),
                          ),
                          _heroTabBtn(
                            key: const ValueKey('revTabForecast'),
                            label: _healthReport != null
                                ? 'Health ${_healthReport!.overallScore} · Forecast'
                                : 'Health & Forecast',
                            selected: _activeTab == 1,
                            onTap: () => setState(() => _activeTab = 1),
                          ),
                        ],
                      ),
                    ),
                    if (_activeTab == 0) ...[
                      const SizedBox(height: 10),
                      // Month Selector Pills
                      SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      child: Row(
                        children: months.map((m) {
                          final sel = m.monthKey == active.monthKey;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              key: ValueKey('revenue_month_${m.monthKey}'),
                              borderRadius: BorderRadius.circular(999),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedMonthKey = m.monthKey);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: sel
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: sel
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  m.fullLabel,
                                  style: AppTheme.display(
                                    fontSize: 11.5,
                                    fontWeight: sel
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: sel
                                        ? const Color(0xFF0F514A)
                                        : hg.heroInk,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    ],
                  ],
                ],
              ),
            ),

            // Body Content
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: hg.brand))
                  : _activeTab == 1 && _healthReport != null
                      ? HgIntelligenceForecastTab(
                          report: _healthReport!,
                          isMasked: isMasked,
                        )
                      : active == null
                      ? const HgEmptyState(
                          icon: Icons.bar_chart_rounded,
                          title: 'No Revenue Recorded Yet',
                          message:
                              'Collect monthly rent or generate dues to see your monthly income breakdown here.',
                        )
                      : RefreshIndicator(
                          color: hg.brand,
                          onRefresh: _loadData,
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              14,
                              16,
                              32 + MediaQuery.of(context).padding.bottom,
                            ),
                            children: [
                              // 1. 6-Month Revenue Comparison Chart
                              _buildCardShell(
                                hg,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        PhosphorIcon(
                                          HgIcons.trendUpDuotone,
                                          size: 19,
                                          color: hg.brand,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '6-Month Collection Trend',
                                            style: AppTheme.display(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                              color: hg.ink,
                                            ),
                                          ),
                                        ),
                                        _legendDot(hg.brand, 'Collected'),
                                        const SizedBox(width: 8),
                                        _legendDot(hg.danger, 'Pending'),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    SizedBox(
                                      height: 144,
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: _buildBarColumns(
                                          hg,
                                          months,
                                          active.monthKey,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // 2. Payment Mode Mix (UPI vs Cash)
                              _buildPaymentMixCard(hg, active),
                              const SizedBox(height: 14),

                              // 3. Floor-Wise Yield Leaderboard
                              if (active.floorYields.isNotEmpty) ...[
                                _buildFloorYieldCard(hg, active),
                                const SizedBox(height: 14),
                              ],

                              // 4. Monthly Bills Breakdown
                              Row(
                                children: [
                                  Text(
                                    '${active.fullLabel} Ledger',
                                    style: AppTheme.display(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: hg.ink,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${active.paidCount} paid · ${active.unpaidCount} pending',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: hg.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (active.records.isEmpty)
                                _buildCardShell(
                                  hg,
                                  child: Text(
                                    'No rent records logged for ${active.fullLabel}.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: hg.inkSecondary,
                                    ),
                                  ),
                                )
                              else
                                _buildCardShell(
                                  hg,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    children: [
                                      for (int i = 0;
                                          i < active.records.length && i < 25;
                                          i++) ...[
                                        if (i > 0)
                                          Divider(height: 1, color: hg.border),
                                        _buildLedgerRow(hg, active.records[i]),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _heroTabBtn({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7.5),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                label,
                style: AppTheme.display(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? const Color(0xFF0B6E66) : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroMetaChip(String text, Color dot) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: AppTheme.display(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: context.hg.inkMuted,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBarColumns(
    HgColors hg,
    List<MonthlyRevenueSummary> months,
    String activeKey,
  ) {
    final maxBilled = months.fold<double>(
      1.0,
      (prev, m) => math.max(prev, m.billed),
    );
    return months.map((m) {
      final isSel = m.monthKey == activeKey;
      final totalH = (m.billed / maxBilled) * 92.0;
      final barHeight = math.max(10.0, totalH);
      final collectedFlex = m.billed <= 0
          ? 0
          : ((m.collected / m.billed).clamp(0.0, 1.0) * 1000).round();
      final pendingFlex =
          m.billed <= 0 ? 0 : (1000 - collectedFlex).clamp(0, 1000);

      return Expanded(
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _selectedMonthKey = m.monthKey);
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    AppCurrency.compact(m.collected),
                    style: AppTheme.display(
                      fontSize: 9.8,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      color: isSel ? hg.brand : hg.inkMuted,
                      tabular: true,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  width: 26,
                  height: barHeight,
                  decoration: BoxDecoration(
                    color: hg.surfaceTonal,
                    borderRadius: BorderRadius.circular(9),
                    border: isSel
                        ? Border.all(color: hg.brand, width: 1.5)
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      if (pendingFlex > 0)
                        Expanded(
                          flex: pendingFlex,
                          child: Container(
                            width: double.infinity,
                            color: hg.danger.withValues(
                              alpha: isSel ? 0.72 : 0.42,
                            ),
                          ),
                        ),
                      if (collectedFlex > 0)
                        Expanded(
                          flex: collectedFlex,
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: isSel
                                    ? [hg.brand, hg.vacant]
                                    : [
                                        hg.brand.withValues(alpha: 0.55),
                                        hg.vacant.withValues(alpha: 0.65),
                                      ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  m.shortLabel,
                  style: AppTheme.display(
                    fontSize: 11,
                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                    color: isSel ? hg.ink : hg.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _buildPaymentMixCard(HgColors hg, MonthlyRevenueSummary m) {
    final total = m.collected;
    final upiPct = total <= 0 ? 0 : ((m.upiCollected / total) * 100).round();
    final cashPct = total <= 0 ? 0 : ((m.cashCollected / total) * 100).round();
    final otherPct = total <= 0 ? 0 : (100 - upiPct - cashPct).clamp(0, 100);

    Widget mixRow(Color color, String label, double amount, int pct) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w600,
                  color: hg.inkSecondary,
                ),
              ),
            ),
            Text(
              AppCurrency.format(amount),
              style: AppTheme.display(
                fontSize: 12.8,
                fontWeight: FontWeight.w800,
                color: hg.ink,
                tabular: true,
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 34,
              child: Text(
                '$pct%',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: hg.inkMuted,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildCardShell(
      hg,
      child: Row(
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: CustomPaint(
              painter: _PaymentMixRingPainter(
                upi: m.upiCollected,
                cash: m.cashCollected,
                other: m.otherCollected,
                upiColor: hg.brand,
                cashColor: hg.vacant,
                otherColor: hg.warning,
                trackColor: hg.surfaceTonal,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$upiPct%',
                      style: AppTheme.display(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: hg.ink,
                        tabular: true,
                      ),
                    ),
                    Text(
                      'UPI',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: hg.brand,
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
                Text(
                  'Cash vs. UPI Mix',
                  style: AppTheme.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: hg.ink,
                  ),
                ),
                const SizedBox(height: 6),
                mixRow(hg.brand, 'UPI / Online', m.upiCollected, upiPct),
                mixRow(hg.vacant, 'Cash', m.cashCollected, cashPct),
                if (m.otherCollected > 0)
                  mixRow(hg.warning, 'Other', m.otherCollected, otherPct),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloorYieldCard(HgColors hg, MonthlyRevenueSummary m) {
    final maxFloor = m.floorYields.fold<double>(
      1.0,
      (prev, f) => math.max(prev, f.total),
    );
    return _buildCardShell(
      hg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PhosphorIcon(HgIcons.buildingsDuotone, size: 19, color: hg.brand),
              const SizedBox(width: 8),
              Text(
                'Floor-Wise Yield',
                style: AppTheme.display(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: hg.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final f in m.floorYields) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        f.floorNumber == 0
                            ? 'Ground Floor'
                            : 'Floor ${f.floorNumber}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        AppCurrency.format(f.collected),
                        style: AppTheme.display(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                          color: hg.vacant,
                          tabular: true,
                        ),
                      ),
                      if (f.pending > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '· ${AppCurrency.compact(f.pending)} due',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: hg.danger,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 7,
                      child: Row(
                        children: [
                          if (f.collected > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                ((f.collected / maxFloor) * 100).round(),
                              ),
                              child: Container(color: hg.brand),
                            ),
                          if (f.pending > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                ((f.pending / maxFloor) * 100).round(),
                              ),
                              child: Container(
                                color: hg.danger.withValues(alpha: 0.45),
                              ),
                            ),
                          if (f.total < maxFloor)
                            Expanded(
                              flex: math.max(
                                1,
                                (((maxFloor - f.total) / maxFloor) * 100)
                                    .round(),
                              ),
                              child: Container(color: hg.surfaceTonal),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLedgerRow(HgColors hg, Map<String, dynamic> d) {
    final name = d['resident_name'] as String? ?? 'Resident';
    final room = d['room_number'] as String? ?? '';
    final bed = d['bed_label'] as String? ?? '';
    final amount = (d['amount'] as num?)?.toDouble() ?? 0.0;
    final status = (d['status'] as String? ?? '').toLowerCase();
    final isPaid = status == 'paid';
    final mode = (d['payment_mode'] as String? ?? '').trim();
    final dateStr = isPaid
        ? (d['paid_date'] as String? ?? d['due_date'] as String? ?? '')
        : (d['due_date'] as String? ?? '');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isPaid ? hg.vacantSoft : hg.dangerSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              isPaid ? HgIcons.checkCircle : Icons.schedule_rounded,
              size: 18,
              color: isPaid ? hg.vacant : hg.danger,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.display(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Room $room · Bed $bed${mode.isNotEmpty ? ' · $mode' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.2, color: hg.inkSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AppCurrency.format(amount.abs()),
                style: AppTheme.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isPaid ? hg.vacant : hg.danger,
                  tabular: true,
                ),
              ),
              const SizedBox(height: 2),
              HgStatusBadge(
                label: isPaid
                    ? (dateStr.isNotEmpty ? AppDate.display(dateStr) : 'Paid')
                    : 'Pending',
                foreground: isPaid ? hg.vacant : hg.danger,
                background: isPaid ? hg.vacantSoft : hg.dangerSoft,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardShell(
    HgColors hg, {
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: hg.isDark ? null : hg.surface,
        gradient: hg.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF112024), Color(0xFF0D191D)],
              )
            : null,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: hg.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2ECEA),
        ),
        boxShadow: hg.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x0E0B4F4A),
                  blurRadius: 18,
                  spreadRadius: -3,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _PaymentMixRingPainter extends CustomPainter {
  final double upi;
  final double cash;
  final double other;
  final Color upiColor;
  final Color cashColor;
  final Color otherColor;
  final Color trackColor;

  const _PaymentMixRingPainter({
    required this.upi,
    required this.cash,
    required this.other,
    required this.upiColor,
    required this.cashColor,
    required this.otherColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 8.0;
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final total = upi + cash + other;
    if (total <= 0) return;

    double start = -math.pi / 2;
    void drawSeg(double val, Color color) {
      if (val <= 0) return;
      final sweep = (val / total) * 2 * math.pi;
      canvas.drawArc(
        rect,
        start,
        (sweep - 0.06).clamp(0.04, 2 * math.pi),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      start += sweep;
    }

    drawSeg(upi, upiColor);
    drawSeg(cash, cashColor);
    drawSeg(other, otherColor);
  }

  @override
  bool shouldRepaint(covariant _PaymentMixRingPainter old) =>
      old.upi != upi || old.cash != cash || old.other != other;
}
