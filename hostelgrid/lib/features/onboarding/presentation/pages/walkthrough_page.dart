import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_bed_illustration_tile.dart';
import '../../../../core/widgets/hg_brand_logo.dart';
import '../../../../core/widgets/hg_dashed_card.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_surface_card.dart';

class WalkthroughPage extends StatefulWidget {
  const WalkthroughPage({super.key});

  @override
  State<WalkthroughPage> createState() => _WalkthroughPageState();
}

class _WalkthroughPageState extends State<WalkthroughPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = <_WalkthroughSlide>[
    _WalkthroughSlide(
      eyebrow: 'Spatial Inventory',
      title: 'Visual 2D Bed Matrix',
      tagline: 'Floor-by-floor occupancy at a glance',
      description:
          'Replace paper registers and spreadsheets with a live floor plan showing every bed code, status, and roommate match.',
      highlights: [
        'Discrete bed codes (101-A, 101-B, 202-C) per floor and sharing type',
        'Clear status colors: Vacant (Emerald), Occupied (Blue), Notice (Amber), Hold (Violet)',
        'Spot Availability Finder for immediate and upcoming move-in dates',
      ],
    ),
    _WalkthroughSlide(
      eyebrow: 'Rent & Cashflow',
      title: 'Smart Rent & Collections',
      tagline: 'Day-anchored cycles with 1-tap WhatsApp reminders',
      description:
          'Track joining-day rent cycles, part payments, grace periods, and daily late fines. WhatsApp opens pre-filled so you review and press Send.',
      highlights: [
        '1-tap WhatsApp payment reminders and receipts with your UPI ID',
        'Automatic late fine calculation after your configured grace window',
        'Promise-to-Pay (PTP) snooze to quiet alerts until the agreed date',
      ],
    ),
    _WalkthroughSlide(
      eyebrow: 'Fast Onboarding',
      title: '60-Second Walk-In Intake',
      tagline: 'From inquiry to assigned bed in under a minute',
      description:
          'Record resident phone, guardian contact, workplace, agreed rent, and house rules directly on your device—no paperwork required.',
      highlights: [
        '10-digit mobile validation and optional age and workplace records',
        'Filter vacant beds by floor and sharing with roommate fit preview',
        'Supports monthly stays, past-month balances, and day-wise stays',
      ],
    ),
    _WalkthroughSlide(
      eyebrow: 'Move-Outs & Refunds',
      title: 'Smart Notice & Vacate Pipeline',
      tagline: 'Clear deposit settlements before freeing a bed',
      description:
          'Monitor notice periods, reserve vacating beds for incoming residents, and settle pending dues and incident fines accurately at checkout.',
      highlights: [
        'Notice compliance tracker against your hostel notice-period policy',
        'Automatic deposit breakdown: Deposit minus pending rent and open fines',
        'Seamless bed handoff to vacant or next-resident advance hold',
      ],
    ),
  ];

  Future<void> _finishWalkthrough() async {
    HapticFeedback.lightImpact();
    if (sl.isRegistered<SharedPrefsService>()) {
      await sl<SharedPrefsService>().setBool('has_seen_walkthrough', true);
    }
    if (mounted) {
      try {
        context.go('/login');
      } catch (_) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  void _onNextTapped() {
    HapticFeedback.selectionClick();
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishWalkthrough();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildPreview(BuildContext context, int index) {
    final hg = context.hg;
    switch (index) {
      case 0:
        return _HeroShowcaseFrame(
          caption: 'Floor 1 · Room 102 · 2-Share AC',
          badge: '1 Vacant',
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: hg.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: hg.occupiedBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HgMiniBedGraphic(
                        state: HgBedVisualState.occupied,
                        width: 26,
                        height: 36,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '102-A',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.display(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: hg.occupied,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: hg.vacant,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Amit Patel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: hg.ink,
                              ),
                            ),
                            Text(
                              'Paid',
                              style: TextStyle(fontSize: 10.5, color: hg.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HgDashedCard(
                  borderColor: hg.vacant,
                  backgroundColor: hg.vacantSoft,
                  borderRadius: 13,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HgMiniBedGraphic(
                        state: HgBedVisualState.vacant,
                        width: 26,
                        height: 36,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '102-B',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.display(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: hg.vacant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ready now',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: hg.ink,
                              ),
                            ),
                            Text(
                              '₹10,000',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: hg.vacant,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case 1:
        return _HeroShowcaseFrame(
          caption: 'Monthly Rent Ledger · 1-Tap Reminder',
          badge: 'UPI Ready',
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hg.surface,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.whatsappDuotone,
                  color: hg.vacant,
                  background: hg.vacantSoft,
                  size: 40,
                  iconSize: 20,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kiran Reddy · Bed 105-B',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Rent due · Auto-grace + UPI link',
                        style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹10,000',
                  style: AppTheme.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: hg.brand,
                    tabular: true,
                  ),
                ),
              ],
            ),
          ),
        );
      case 2:
        return _HeroShowcaseFrame(
          caption: '60s Walk-In Intake · Instant Allotment',
          badge: 'Zero Paper',
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hg.surface,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.userPlusDuotone,
                  color: hg.brand,
                  background: hg.brandSoft,
                  size: 40,
                  iconSize: 20,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Suresh Kumar',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Bed 201-C · ₹8,000/mo · Deposit ₹4,000',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: hg.inkSecondary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(HgIcons.checkCircle, color: hg.vacant, size: 22),
              ],
            ),
          ),
        );
      default:
        return _HeroShowcaseFrame(
          caption: 'Checkout Settlement Summary',
          badge: '15d Notice',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: hg.surface,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MiniStat(label: 'Deposit', value: '₹8,000', color: hg.ink),
                _MiniStat(label: 'Dues', value: '-₹1,500', color: hg.warning),
                _MiniStat(label: 'Net Refund', value: '₹6,500', color: hg.vacant),
              ],
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: hg.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const HgBrandLogo(markSize: 28, wordmarkSize: 19),
                  TextButton(
                    key: const Key('walkthrough_skip_button'),
                    onPressed: _finishWalkthrough,
                    style: TextButton.styleFrom(
                      foregroundColor: hg.inkSecondary,
                    ),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),

            // Slides
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPreview(context, index),
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: hg.brandSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                slide.eyebrow,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: hg.brand,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.title,
                              style: AppTheme.display(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                height: 1.12,
                                color: hg.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              slide.tagline,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: hg.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.description,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: hg.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 18),
                            HgSurfaceCard(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 14),
                              child: Column(
                                children: [
                                  for (var i = 0; i < slide.highlights.length; i++) ...[
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(top: 1),
                                          child: Icon(
                                            HgIcons.checkCircle,
                                            size: 18,
                                            color: hg.brand,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            slide.highlights[i],
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              height: 1.42,
                                              color: hg.ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (i < slide.highlights.length - 1) ...[
                                      const SizedBox(height: 10),
                                      Divider(color: hg.border, height: 1),
                                      const SizedBox(height: 10),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Elevated Bottom Controls
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              decoration: BoxDecoration(
                color: hg.surface,
                border: Border(top: BorderSide(color: hg.border)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: List.generate(_slides.length, (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          key: Key('walkthrough_dot_$index'),
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.only(right: 6),
                          height: 7,
                          width: isActive ? 26 : 7,
                          decoration: BoxDecoration(
                            color: isActive ? hg.brand : hg.borderStrong,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      }),
                    ),
                    ElevatedButton(
                      key: isLast
                          ? const Key('walkthrough_get_started_button')
                          : const Key('walkthrough_next_button'),
                      onPressed: _onNextTapped,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLast ? hg.vacant : hg.brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(140, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(isLast ? 'Get Started' : 'Continue'),
                          const SizedBox(width: 6),
                          const Icon(HgIcons.arrowRight, size: 15),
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
    );
  }
}

class _WalkthroughSlide {
  final String eyebrow;
  final String title;
  final String tagline;
  final String description;
  final List<String> highlights;

  const _WalkthroughSlide({
    required this.eyebrow,
    required this.title,
    required this.tagline,
    required this.description,
    required this.highlights,
  });
}

class _HeroShowcaseFrame extends StatelessWidget {
  final String caption;
  final String badge;
  final Widget child;

  const _HeroShowcaseFrame({
    required this.caption,
    required this.badge,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return HgHeroCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: hg.heroInkMuted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: hg.heroSurfaceGlass,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: hg.heroBorderGlass),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6EE7B7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: hg.inkMuted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.display(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
            tabular: true,
          ),
        ),
      ],
    );
  }
}
