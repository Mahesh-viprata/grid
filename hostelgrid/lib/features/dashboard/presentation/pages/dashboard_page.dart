import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/privacy_mask_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/widgets/hg_animated_counter.dart';
import '../../../../core/widgets/hg_brand_logo.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_occupancy_bar.dart';
import '../../../../core/widgets/hg_occupancy_ring.dart';
import '../../../../core/widgets/hg_portfolio_switcher_sheet.dart';
import '../../../../core/widgets/hg_pressable.dart';
import '../../../../core/widgets/hg_section_header.dart';
import '../../../../core/widgets/hg_shift_handover_sheet.dart';
import '../../../../core/widgets/hg_spotlight_search_sheet.dart';
import '../../../../core/widgets/hg_status_badge.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../domain/entities/dashboard_metrics.dart';
import '../bloc/dashboard_bloc.dart';
import '../widgets/hg_today_focus_strip.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    sl<DashboardBloc>().add(const LoadDashboardMetrics());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sl.isRegistered<NotificationService>()) {
        sl<NotificationService>().requestPermissions();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      sl<DashboardBloc>().add(const LoadDashboardMetrics());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<DashboardBloc>.value(
      value: sl<DashboardBloc>(),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatefulWidget {
  const _DashboardView();

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  Future<void> _pushAndRefresh(String path) async {
    await context.push(path);
    if (mounted) {
      context.read<DashboardBloc>().add(const LoadDashboardMetrics());
    }
  }

  Widget _heroCircleAction({
    required Key key,
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 16.5, color: color),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: hg.canvas,
        body: RefreshIndicator(
          color: hg.gold,
          onRefresh: () async {
            context.read<DashboardBloc>().add(const LoadDashboardMetrics());
            await Future<void>.delayed(const Duration(milliseconds: 250));
          },
          child: BlocBuilder<DashboardBloc, DashboardState>(
            builder: (context, state) {
              if (state is DashboardLoading || state is DashboardInitial) {
                return Center(child: CircularProgressIndicator(color: hg.brand));
              }
              if (state is DashboardError) {
                return SafeArea(
                  child: HgEmptyState(
                    duotoneIcon: HgIcons.shieldWarningDuotone,
                    accentColor: hg.danger,
                    title: 'Could not load dashboard',
                    message: state.message,
                    actionLabel: 'Retry',
                    onAction: () => context
                        .read<DashboardBloc>()
                        .add(const LoadDashboardMetrics()),
                  ),
                );
              }
              if (state is! DashboardLoaded) {
                return const SizedBox.shrink();
              }

              final m = state.metrics;
              final activeTotal = m.occupiedBeds + m.vacatingBeds;
              final fillPct = m.totalBeds > 0
                  ? ((activeTotal / m.totalBeds) * 100).round()
                  : 0;

              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. FULL-BLEED MATTE OBSIDIAN COMMAND VAULT (Edge-to-Edge)
                    HgHeroCard(
                      fullBleedTop: true,
                      borderRadius: 26,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: SafeArea(
                        bottom: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Integrated Luxury Vault Header Row
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 12),
                              child: Row(
                                children: [
                                  const HgBrandLogo(
                                    markSize: 25,
                                    wordmarkSize: 19,
                                    onHero: true,
                                  ),
                                  const Spacer(),
                                  // Wave D1: Global Spotlight Command Palette
                                  _heroCircleAction(
                                    key: const ValueKey('dashboardSpotlightBtn'),
                                    icon: Icons.search_rounded,
                                    tooltip: 'Quick Command Search',
                                    color: hg.heroInk,
                                    onTap: () => showHgSpotlightSearchSheet(context),
                                  ),
                                  const SizedBox(width: 6),
                                  // Wave E3: Front-Desk Privacy Mask Toggle
                                  ValueListenableBuilder<bool>(
                                    valueListenable: PrivacyMaskController.isMasked,
                                    builder: (_, masked, _) => _heroCircleAction(
                                      key: const ValueKey('dashboardPrivacyMaskBtn'),
                                      icon: masked
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      tooltip: masked ? 'Show Amounts' : 'Hide Amounts',
                                      color: masked ? const Color(0xFFFDE68A) : hg.heroInk,
                                      onTap: PrivacyMaskController.toggle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  // Wave E3: Daily Shift Handover Summary
                                  _heroCircleAction(
                                    key: const ValueKey('dashboardShiftHandoverBtn'),
                                    icon: Icons.summarize_rounded,
                                    tooltip: 'Daily Shift Handover',
                                    color: hg.heroInk,
                                    onTap: () => showHgShiftHandoverSheet(context),
                                  ),
                                  const SizedBox(width: 6),
                                  HgPressable(
                                    onTap: () => _pushAndRefresh('/admission'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: hg.heroAccent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: hg.heroAccent.withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            HgIcons.userPlus,
                                            size: 14,
                                            color: hg.heroAccent,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Walk-in',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: hg.heroInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Property Identity + Champagne Gold Occupancy Gauge
                            Row(
                              children: [
                                HgOccupancyRing(
                                  percent: fillPct.toDouble(),
                                  size: 54,
                                  strokeWidth: 4.8,
                                  activeColor: hg.heroAccent,
                                  trackColor: Colors.white.withValues(alpha: 0.14),
                                  textColor: hg.heroInk,
                                  subtitle: 'Full',
                                  subtitleColor: hg.heroInkMuted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        key: const ValueKey('portfolioSwitcherBtn'),
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () => showHgPortfolioSwitcherSheet(
                                          context: context,
                                          currentPropertyName: m.propertyName,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 2),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  m.propertyName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: AppTheme.display(
                                                    fontSize: 19,
                                                    fontWeight: FontWeight.w700,
                                                    color: hg.heroInk,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 20,
                                                color: hg.heroAccent,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          _VaultMetaTag('${m.totalBeds} beds'),
                                          _VaultMetaTag(
                                              '${m.floorSummaries.length} floors'),
                                          const _VaultMetaTag(
                                            'On-device',
                                            dotColor: Color(0xFF2DD49F),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Luminous 4-State Occupancy Beam
                            HgOccupancyBar(
                              vacant: m.availableBeds,
                              occupied: m.occupiedBeds,
                              vacating: m.vacatingBeds,
                              hold: m.holdBeds,
                              height: 6.5,
                              occupiedColor: const Color(0xFF7DD3FC),
                              trackColor: Colors.white.withValues(alpha: 0.18),
                              dividerColor: const Color(0xFF0B6E66),
                            ),
                            const SizedBox(height: 10),

                            // Hairline-Divided 4-Column Telemetry Strip (Zero Nested Boxes)
                            Row(
                              children: [
                                _HeroStatCell(
                                  label: 'Vacant',
                                  count: m.availableBeds,
                                  dotColor: const Color(0xFF6EE7B7),
                                ),
                                _vaultDivider(),
                                _HeroStatCell(
                                  label: 'Occupied',
                                  count: m.occupiedBeds,
                                  dotColor: const Color(0xFF7DD3FC),
                                ),
                                _vaultDivider(),
                                _HeroStatCell(
                                  label: 'Notice',
                                  count: m.vacatingBeds,
                                  dotColor: const Color(0xFFFCD34D),
                                ),
                                _vaultDivider(),
                                _HeroStatCell(
                                  label: 'Hold',
                                  count: m.holdBeds,
                                  dotColor: const Color(0xFFC4B5FD),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Crisp Pure White Primary + Translucent Glass Secondary CTAs
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 41,
                                    child: ElevatedButton.icon(
                                      onPressed: () =>
                                          _pushAndRefresh('/admission'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: const Color(0xFF0F766E),
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                      icon: const Icon(HgIcons.userPlus,
                                          size: 15),
                                      label: const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('Admit Walk-in'),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 41,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _pushAndRefresh('/availability'),
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: hg.heroSurfaceGlass,
                                        foregroundColor: hg.heroInk,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        side: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.16),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                      icon: Icon(HgIcons.search,
                                          size: 15, color: hg.heroAccent),
                                      label: const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('Spot Availability'),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Body Content on Warm Limestone / Obsidian Canvas
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 2. Tactile Squircle Quick-Action Command Row
                          Row(
                            children: [
                              Expanded(
                                child: _QuickCommandTile(
                                  label: 'Walk-in',
                                  icon: HgIcons.userPlusDuotone,
                                  color: hg.isDark ? hg.gold : hg.ink,
                                  onTap: () => _pushAndRefresh('/admission'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCommandTile(
                                  label: 'Find Bed',
                                  icon: HgIcons.searchDuotone,
                                  color: hg.vacant,
                                  badgeCount: m.availableBeds,
                                  badgeColor: hg.vacant,
                                  onTap: () => _pushAndRefresh('/availability'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCommandTile(
                                  label: 'Collect',
                                  icon: HgIcons.walletDuotone,
                                  color: m.unpaidBillsCount > 0
                                      ? hg.danger
                                      : hg.gold,
                                  badgeCount: m.unpaidBillsCount,
                                  badgeColor: hg.danger,
                                  onTap: () => context.go('/dues'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCommandTile(
                                  label: 'Log Issue',
                                  icon: HgIcons.wrenchDuotone,
                                  color: hg.warning,
                                  onTap: () => context.go('/incidents'),
                                ),
                              ),
                            ],
                          ),

                          // 2b. Morning Warden "Today's Focus" Strip (auto-hides when clear)
                          HgTodayFocusStrip(
                            counts: TodayFocusCounts(
                              ptpDueToday: m.ptpDueToday,
                              arrivalsToday: m.arrivalsToday,
                              exitsSoon: m.exitsSoon,
                              overdueReminders: m.overdueReminders,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 3. ASYMMETRIC EDITORIAL OPERATIONS BENTO + Monthly Revenue Entry
                          HgSectionHeader(
                            title: 'Operations',
                            actionLabel: 'Monthly Revenue',
                            onAction: () => _pushAndRefresh('/revenue'),
                          ),
                          const SizedBox(height: 8),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Left Featured Vertical Pending Dues Card (Crisp Airy Surface)
                                Expanded(
                                  flex: 11,
                                  child: HgPressable(
                                    onTap: () => context.go('/dues'),
                                    child: Container(
                                      padding: const EdgeInsets.all(13),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: m.pendingDuesSum > 0
                                              ? (hg.isDark
                                                  ? const [
                                                      Color(0xFF1F1218),
                                                      Color(0xFF121A1F),
                                                    ]
                                                  : const [
                                                      Color(0xFFFFFFFF),
                                                      Color(0xFFFFF5F6),
                                                    ])
                                              : (hg.isDark
                                                  ? const [
                                                      Color(0xFF0E2524),
                                                      Color(0xFF0F1A1D),
                                                    ]
                                                  : const [
                                                      Color(0xFFFFFFFF),
                                                      Color(0xFFF0FDFA),
                                                    ]),
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: m.pendingDuesSum > 0
                                              ? hg.dangerBorder
                                              : hg.vacantBorder,
                                          width: 1.15,
                                        ),
                                        boxShadow: hg.cardShadow,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 32,
                                                height: 32,
                                                decoration: BoxDecoration(
                                                  color: m.pendingDuesSum > 0
                                                      ? hg.dangerSoft
                                                      : hg.vacantSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                alignment: Alignment.center,
                                                child: PhosphorIcon(
                                                  HgIcons.walletDuotone,
                                                  size: 17,
                                                  color: m.pendingDuesSum > 0
                                                      ? hg.danger
                                                      : hg.vacant,
                                                ),
                                              ),
                                              const Spacer(),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7.5,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: m.unpaidBillsCount > 0
                                                      ? hg.dangerSoft
                                                      : hg.vacantSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                  border: Border.all(
                                                    color: m.unpaidBillsCount > 0
                                                        ? hg.dangerBorder
                                                        : hg.vacantBorder,
                                                  ),
                                                ),
                                                child: Text(
                                                  m.unpaidBillsCount > 0
                                                      ? '${m.unpaidBillsCount} unpaid'
                                                      : 'Settled',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: m.unpaidBillsCount > 0
                                                        ? hg.danger
                                                        : hg.vacant,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment: Alignment.centerLeft,
                                                child: ValueListenableBuilder<bool>(
                                                  valueListenable:
                                                      PrivacyMaskController.isMasked,
                                                  builder: (_, masked, _) => masked
                                                      ? Text(
                                                          '₹•••••',
                                                          style: AppTheme.display(
                                                            fontSize: 22,
                                                            fontWeight: FontWeight.w800,
                                                            color: hg.ink,
                                                            tabular: true,
                                                          ),
                                                        )
                                                      : HgAnimatedCounter(
                                                          value: m.pendingDuesSum,
                                                          isCurrency: true,
                                                          style: AppTheme.display(
                                                            fontSize: 22,
                                                            fontWeight: FontWeight.w800,
                                                            color: hg.ink,
                                                            tabular: true,
                                                          ),
                                                        ),
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      'Pending Dues',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: hg.inkSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                  Icon(
                                                    HgIcons.caretRight,
                                                    size: 13,
                                                    color: m.pendingDuesSum > 0
                                                        ? hg.danger
                                                        : hg.brand,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),

                                // Right Stacked Architectural Paper Pair
                                Expanded(
                                  flex: 10,
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: _OpMetricTile(
                                          title: 'Total Residents',
                                          numericValue: m.occupiedBeds,
                                          isCurrency: false,
                                          subtitle:
                                              '${m.occupancyRate.toStringAsFixed(0)}% filled',
                                          icon: HgIcons.usersDuotone,
                                          accent: hg.occupied,
                                          accentBg: hg.occupiedSoft,
                                          onTap: () =>
                                              _pushAndRefresh('/residents'),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Expanded(
                                        child: _OpMetricTile(
                                          title: 'Notice Pipeline',
                                          numericValue: m.vacatingBeds,
                                          isCurrency: false,
                                          subtitle: m.vacatingBeds == 1
                                              ? '1 vacating'
                                              : '${m.vacatingBeds} vacating',
                                          icon: HgIcons.signOutDuotone,
                                          accent: hg.vacating,
                                          accentBg: hg.vacatingSoft,
                                          onTap: () =>
                                              _pushAndRefresh('/vacating'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 9),

                          // Full-Width Slim Emerald Architectural Intake Strip (60s Intake)
                          HgPressable(
                            onTap: () => _pushAndRefresh('/admission'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: hg.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: hg.vacant.withValues(
                                      alpha: hg.isDark ? 0.35 : 0.42),
                                ),
                              ),
                              child: Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.lightningDuotone,
                                    color: hg.vacant,
                                    background: hg.vacantSoft,
                                    size: 34,
                                    iconSize: 17,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '60s Intake',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: hg.ink,
                                          ),
                                        ),
                                        Text(
                                          '1-Tap Walk-in Form',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: hg.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hg.vacantSoft,
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(color: hg.vacantBorder),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        HgAnimatedCounter(
                                          value: m.availableBeds,
                                          isCurrency: false,
                                          style: AppTheme.display(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: hg.vacant,
                                            tabular: true,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'ready',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: hg.vacant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 4. Live Architectural Floors Skyline + Wave D2 Building Digital Twin Entry
                          Row(
                            children: [
                              Text(
                                'Floors Overview',
                                style: AppTheme.display(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: hg.ink,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7.5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: hg.brandSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${m.floorSummaries.length}',
                                  style: AppTheme.display(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: hg.brand,
                                    tabular: true,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              InkWell(
                                key: const ValueKey('dashboardBuildingTwinBtn'),
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _pushAndRefresh('/building-twin'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hg.brandSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: hg.brand.withValues(alpha: 0.30),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.layers_rounded,
                                        size: 13,
                                        color: hg.brand,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Building Twin',
                                        style: AppTheme.display(
                                          fontSize: 11.2,
                                          fontWeight: FontWeight.w800,
                                          color: hg.brand,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => context.go('/matrix'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 3,
                                  ),
                                  child: Text(
                                    'Matrix',
                                    style: AppTheme.display(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w700,
                                      color: hg.inkSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (m.floorSummaries.isEmpty)
                            HgSurfaceCard(
                              child: Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.buildingsDuotone,
                                    color: hg.inkMuted,
                                    background: hg.surfaceTonal,
                                    size: 38,
                                    iconSize: 19,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'No floors configured yet. Add rooms in Bed Matrix.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: hg.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            SizedBox(
                              height: 120,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.none,
                                itemCount: m.floorSummaries.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  final f = m.floorSummaries[index];
                                  final ratio = f.totalBeds > 0
                                      ? (f.occupiedBeds / f.totalBeds)
                                          .clamp(0.0, 1.0)
                                      : 0.0;
                                  return HgPressable(
                                    onTap: () => context.go('/matrix'),
                                    child: Container(
                                      width: 166,
                                      decoration: BoxDecoration(
                                        color: hg.surface,
                                        borderRadius: BorderRadius.circular(15),
                                        border: Border.all(color: hg.border),
                                        boxShadow: hg.cardShadow,
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          // Clean Soft Mint-Teal Architectural Floor Cap
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: hg.isDark
                                                  ? const Color(0xFF132C2E)
                                                  : hg.brandSoft,
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: hg.border,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    f.label,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTheme.display(
                                                      fontSize: 13.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: hg.isDark
                                                          ? hg.ink
                                                          : const Color(
                                                              0xFF0F514A),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '${f.roomCount}R',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: hg.brand,
                                                    fontFeatures:
                                                        AppTheme.tabularFigures,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding: const EdgeInsets.all(11),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '${f.occupiedBeds}/${f.totalBeds} occupied',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              hg.inkSecondary,
                                                          fontFeatures: AppTheme
                                                              .tabularFigures,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      // 10-Slot Architectural Window Pane Strip
                                                      Row(
                                                        children: List.generate(
                                                          10,
                                                          (slot) {
                                                            final filledSlots =
                                                                (ratio * 10)
                                                                    .round();
                                                            final isFilled =
                                                                slot <
                                                                    filledSlots;
                                                            return Expanded(
                                                              child: Container(
                                                                height: 5.5,
                                                                margin: EdgeInsets
                                                                    .only(
                                                                  right:
                                                                      slot == 9
                                                                          ? 0
                                                                          : 2.5,
                                                                ),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: isFilled
                                                                      ? hg.brand
                                                                      : (f.vacantBeds >
                                                                              0
                                                                          ? hg.vacant
                                                                              .withValues(alpha: 0.45)
                                                                          : hg.surfaceTonal),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              2),
                                                                ),
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  HgStatusBadge(
                                                    label: f.vacantBeds > 0
                                                        ? '${f.vacantBeds} vacant'
                                                        : 'Full',
                                                    showDot: f.vacantBeds > 0,
                                                    foreground:
                                                        f.vacantBeds > 0
                                                            ? hg.vacant
                                                            : hg.inkSecondary,
                                                    background:
                                                        f.vacantBeds > 0
                                                            ? hg.vacantSoft
                                                            : hg.surfaceTonal,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2.5,
                                                    ),
                                                    fontSize: 10.5,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 20),

                          // 5. Real Live Recent Activity Ledger
                          const HgSectionHeader(title: 'Recent Activity'),
                          const SizedBox(height: 10),
                          if (m.recentActivity.isEmpty)
                            HgSurfaceCard(
                              child: Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.receiptDuotone,
                                    color: hg.inkMuted,
                                    background: hg.surfaceTonal,
                                    size: 38,
                                    iconSize: 19,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Payments, admissions, and incidents recorded on this device will appear here.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: hg.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            HgSurfaceCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  for (var i = 0;
                                      i < m.recentActivity.length;
                                      i++) ...[
                                    _ActivityRow(
                                      item: m.recentActivity[i],
                                      onTap: () {
                                        final route = m.recentActivity[i].route;
                                        if (route == '/dues' ||
                                            route == '/incidents' ||
                                            route == '/matrix') {
                                          context.go(route);
                                        } else {
                                          _pushAndRefresh(route);
                                        }
                                      },
                                    ),
                                    if (i < m.recentActivity.length - 1)
                                      Divider(
                                        height: 1,
                                        indent: 66,
                                        color: hg.border,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _vaultDivider() => Container(
        width: 1,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: Colors.white.withValues(alpha: 0.12),
      );
}

class _VaultMetaTag extends StatelessWidget {
  final String text;
  final Color? dotColor;

  const _VaultMetaTag(this.text, {this.dotColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFFC8CDD8),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStatCell extends StatelessWidget {
  final String label;
  final int count;
  final Color dotColor;

  const _HeroStatCell({
    required this.label,
    required this.count,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: hg.heroInkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '$count',
            style: AppTheme.display(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: hg.heroInk,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCommandTile extends StatelessWidget {
  final String label;
  final PhosphorDuotoneIconData icon;
  final Color color;
  final int badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _QuickCommandTile({
    required this.label,
    required this.icon,
    required this.color,
    this.badgeCount = 0,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return HgPressable(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: hg.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: hg.border),
              boxShadow: hg.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PhosphorIcon(
                  icon,
                  color: color,
                  size: 20,
                  duotoneSecondaryOpacity: 0.25,
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
              ],
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              right: 5,
              top: -5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: badgeColor ?? color,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: hg.canvas, width: 1.5),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OpMetricTile extends StatelessWidget {
  final String title;
  final num numericValue;
  final bool isCurrency;
  final String subtitle;
  final PhosphorDuotoneIconData icon;
  final Color accent;
  final Color accentBg;
  final VoidCallback onTap;

  const _OpMetricTile({
    required this.title,
    required this.numericValue,
    required this.isCurrency,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.accentBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return HgPressable(
      onTap: onTap,
      child: HgSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        borderRadius: 14,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            HgDuotoneBadge(
              icon: icon,
              color: accent,
              background: accentBg,
              size: 32,
              iconSize: 16,
              radius: 9,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: HgAnimatedCounter(
                            value: numericValue,
                            isCurrency: isCurrency,
                            style: AppTheme.display(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: hg.ink,
                              tabular: true,
                            ),
                          ),
                        ),
                      ),
                      Icon(HgIcons.caretRight, size: 11, color: hg.inkMuted),
                    ],
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: hg.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: hg.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final DashboardActivityItem item;
  final VoidCallback onTap;

  const _ActivityRow({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;

    late final PhosphorDuotoneIconData icon;
    late final Color fg;
    late final Color bg;

    switch (item.type) {
      case 'payment':
        icon = HgIcons.currencyInrDuotone;
        fg = hg.vacant;
        bg = hg.vacantSoft;
        break;
      case 'refund':
        icon = HgIcons.signOutDuotone;
        fg = hg.warning;
        bg = hg.warningSoft;
        break;
      case 'incident':
        icon = HgIcons.shieldWarningDuotone;
        fg = hg.danger;
        bg = hg.dangerSoft;
        break;
      default:
        icon = HgIcons.userPlusDuotone;
        fg = hg.brand;
        bg = hg.brandSoft;
        break;
    }

    final displayDate = item.date.length >= 10
        ? AppDate.display(item.date.substring(0, 10))
        : item.date;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            HgDuotoneBadge(
              icon: icon,
              color: fg,
              background: bg,
              size: 38,
              iconSize: 18,
              radius: 11,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: hg.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: hg.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (item.amount > 0)
                  Text(
                    AppCurrency.format(item.amount),
                    style: AppTheme.display(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: item.type == 'incident' ? hg.danger : hg.vacant,
                      tabular: true,
                    ),
                  ),
                if (displayDate.isNotEmpty)
                  Text(
                    displayDate,
                    style: TextStyle(
                      fontSize: 11,
                      color: hg.inkMuted,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
