import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../di/injection_container.dart';
import '../theme/app_colors.dart';
import '../theme/hg_icons.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../features/dues_collections/presentation/bloc/dues_bloc.dart';
import '../../features/dues_collections/domain/entities/due_item.dart';

/// Adaptive Crisp White Floating Pill Dock (Light) / Deep Slate-Teal Dock (Dark).
/// Floats effortlessly in pure crisp white with soft teal active pill and gentle
/// diffused elevation in Light Mode, switching seamlessly to Deep Slate-Teal in Dark Mode.
class ScaffoldWithNavBar extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const ScaffoldWithNavBar({
    super.key,
    required this.navigationShell,
  });

  void _onDestinationSelected(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
    if (index == 0 && sl.isRegistered<DashboardBloc>()) {
      sl<DashboardBloc>().add(const LoadDashboardMetrics());
      if (sl.isRegistered<DuesBloc>()) sl<DuesBloc>().add(const LoadDues());
    } else if (index == 1 && sl.isRegistered<BedMatrixBloc>()) {
      sl<BedMatrixBloc>().add(const LoadBedMatrix());
    } else if (index == 2 && sl.isRegistered<DuesBloc>()) {
      sl<DuesBloc>().add(const LoadDues());
    }
  }

  /// Number of unpaid records, identical to "All Unpaid (n)" on the Dues page.
  static int unpaidCount(List<DueItem> dues) =>
      dues.where((d) => d.status.toLowerCase() != 'paid').length;

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final current = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: hg.canvas,
      body: navigationShell,
      bottomNavigationBar: ColoredBox(
        color: hg.canvas,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: hg.isDark ? null : Colors.white,
                gradient: hg.isDark
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF122328), Color(0xFF0B161A)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: hg.isDark
                      ? const Color(0xFF213B42)
                      : hg.border,
                  width: 1,
                ),
                boxShadow: hg.dockShadow,
              ),
              child: Row(
                children: [
                  _DockItem(
                    label: 'Dashboard',
                    icon: HgIcons.dashboard,
                    activeIcon: HgIcons.dashboardFill,
                    selected: current == 0,
                    onTap: () => _onDestinationSelected(0),
                  ),
                  _DockItem(
                    label: 'Bed Matrix',
                    icon: HgIcons.bed,
                    activeIcon: HgIcons.bedFill,
                    selected: current == 1,
                    onTap: () => _onDestinationSelected(1),
                  ),
                  _DockDuesItem(
                    selected: current == 2,
                    onTap: () => _onDestinationSelected(2),
                  ),
                  _DockItem(
                    label: 'Incidents',
                    icon: HgIcons.incidents,
                    activeIcon: HgIcons.incidentsFill,
                    selected: current == 3,
                    onTap: () => _onDestinationSelected(3),
                  ),
                  _DockItem(
                    label: 'Settings',
                    icon: HgIcons.settings,
                    activeIcon: HgIcons.settingsFill,
                    selected: current == 4,
                    onTap: () => _onDestinationSelected(4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  const _DockItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final activeBg = hg.isDark
        ? hg.brand.withValues(alpha: 0.16)
        : hg.brandSoft;
    final activeBorder = hg.isDark
        ? hg.brand.withValues(alpha: 0.38)
        : hg.brand.withValues(alpha: 0.24);
    final activeIconColor = hg.brand;
    final activeTextColor = hg.isDark ? hg.ink : hg.brandPressed;
    final mutedColor = hg.isDark ? const Color(0xFF7B979C) : hg.inkMuted;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            splashColor: hg.brand.withValues(alpha: 0.14),
            highlightColor: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? activeBorder : Colors.transparent,
                  width: 1,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.07 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      selected ? activeIcon : icon,
                      size: 20.5,
                      color: selected ? activeIconColor : mutedColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.2,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: -0.1,
                      color: selected ? activeTextColor : mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockDuesItem extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;

  const _DockDuesItem({
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final activeBg = hg.isDark
        ? hg.brand.withValues(alpha: 0.16)
        : hg.brandSoft;
    final activeBorder = hg.isDark
        ? hg.brand.withValues(alpha: 0.38)
        : hg.brand.withValues(alpha: 0.24);
    final activeIconColor = hg.brand;
    final activeTextColor = hg.isDark ? hg.ink : hg.brandPressed;
    final mutedColor = hg.isDark ? const Color(0xFF7B979C) : hg.inkMuted;

    Widget buildIcon(int count) {
      final glyph = AnimatedScale(
        scale: selected ? 1.07 : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Icon(
          selected ? HgIcons.duesFill : HgIcons.dues,
          size: 20.5,
          color: selected ? activeIconColor : mutedColor,
        ),
      );
      return Badge(
        key: ValueKey('dues_nav_badge_$selected'),
        isLabelVisible: count > 0,
        backgroundColor: const Color(0xFFE11D48),
        textColor: Colors.white,
        offset: const Offset(7, -5),
        label: Text(
          count > 99 ? '99+' : '$count',
          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
        ),
        child: glyph,
      );
    }

    final iconWidget = sl.isRegistered<DuesBloc>()
        ? BlocBuilder<DuesBloc, DuesState>(
            bloc: sl<DuesBloc>(),
            buildWhen: (_, current) => current is DuesLoaded,
            builder: (context, state) {
              final count = state is DuesLoaded
                  ? ScaffoldWithNavBar.unpaidCount(state.dues)
                  : 0;
              return buildIcon(count);
            },
          )
        : buildIcon(0);

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Dues',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            splashColor: hg.brand.withValues(alpha: 0.14),
            highlightColor: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: selected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? activeBorder : Colors.transparent,
                  width: 1,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconWidget,
                  const SizedBox(height: 3),
                  Text(
                    'Dues',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.2,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: -0.1,
                      color: selected ? activeTextColor : mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
