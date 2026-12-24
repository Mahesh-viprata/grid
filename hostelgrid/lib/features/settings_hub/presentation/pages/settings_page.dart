import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/secure_storage_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_pressable.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';
import '../../domain/entities/property.dart';
import '../bloc/settings_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<SettingsBloc>(context, listen: false);
      return const _SettingsPageView();
    } catch (_) {
      return BlocProvider<SettingsBloc>.value(
        value: sl<SettingsBloc>()..add(const LoadSettings()),
        child: const _SettingsPageView(),
      );
    }
  }
}

class _SettingsPageView extends StatefulWidget {
  const _SettingsPageView();

  @override
  State<_SettingsPageView> createState() => _SettingsPageViewState();
}

class _SettingsPageViewState extends State<_SettingsPageView> {
  @override
  void initState() {
    super.initState();
    context.read<SettingsBloc>().add(const LoadSettings());
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        backgroundColor: hg.canvas,
        title: const Text('Settings Hub'),
      ),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          if (state is SettingsLoading || state is SettingsInitial) {
            return Center(child: CircularProgressIndicator(color: hg.brand));
          } else if (state is SettingsError) {
            return HgEmptyState(
              duotoneIcon: HgIcons.shieldWarningDuotone,
              accentColor: hg.danger,
              title: 'Could not load settings',
              message: state.message,
              actionLabel: 'Retry',
              onAction: () => context.read<SettingsBloc>().add(const LoadSettings()),
            );
          } else if (state is SettingsLoaded) {
            return _buildSettingsHub(context, state.property);
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildSettingsHub(BuildContext context, Property property) {
    final hg = context.hg;
    final phoneLabel = property.phone.trim().isNotEmpty ? '+91 ${property.phone.trim()}' : 'Phone not set';
    final hasUpi = property.upiId.trim().isNotEmpty;
    final upiLabel = hasUpi ? property.upiId.trim() : 'UPI not set';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Signature Emerald Obsidian Property Identity Hero Card
          HgHeroCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HgDuotoneBadge(
                      icon: HgIcons.buildingsDuotone,
                      color: hg.heroAccent,
                      background: hg.heroSurfaceGlass,
                      borderColor: hg.heroBorderGlass,
                      size: 48,
                      iconSize: 24,
                      radius: 15,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            property.name.isNotEmpty ? property.name : 'My Hostel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.display(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: hg.heroInk,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            phoneLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: hg.heroInkMuted,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: HgPressable(
                        onTap: () {
                          if (!hasUpi) return;
                          Clipboard.setData(ClipboardData(text: upiLabel));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Copied UPI ID: $upiLabel')),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: hg.heroSurfaceGlass,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: hg.heroBorderGlass),
                          ),
                          child: Row(
                            children: [
                              Icon(HgIcons.wallet, size: 15, color: hg.heroAccent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  upiLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: hg.heroInk,
                                  ),
                                ),
                              ),
                              if (hasUpi)
                                Icon(HgIcons.copy, size: 14, color: hg.heroInkMuted),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    HgPressable(
                      onTap: () async {
                        await context.push('/settings/profile');
                        if (context.mounted) {
                          context.read<SettingsBloc>().add(const LoadSettings());
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Group 1: Appearance & Security
          const _SectionLabel('Appearance & Security'),
          HgSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildThemeRow(context),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'App Security PIN',
                  subtitle: 'Set, change, or disable 4-digit launch lock',
                  icon: HgIcons.lockKeyDuotone,
                  iconColor: hg.advanceHold,
                  iconBg: hg.advanceHoldSoft,
                  onTap: () => context.push('/pin-manage'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Group 2: Property Operations & Automation
          const _SectionLabel('Operational Modules & Configuration'),
          HgSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  title: 'Hostel Profile',
                  subtitle: 'Name, mobile, UPI ID & default security deposit',
                  icon: HgIcons.buildingsDuotone,
                  iconColor: hg.brand,
                  iconBg: hg.brandSoft,
                  onTap: () async {
                    await context.push('/settings/profile');
                    if (context.mounted) {
                      context.read<SettingsBloc>().add(const LoadSettings());
                    }
                  },
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'Due Automations & Late Fines',
                  subtitle:
                      '${property.reminderWindowDays}d reminder · ${property.graceDays}d grace · ₹${property.dailyLateFine.toInt()}/day fine',
                  icon: HgIcons.clockCountdownDuotone,
                  iconColor: hg.warning,
                  iconBg: hg.warningSoft,
                  onTap: () async {
                    await context.push('/settings/due-automation');
                    if (context.mounted) {
                      context.read<SettingsBloc>().add(const LoadSettings());
                    }
                  },
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'Hostel Rules & Policies',
                  subtitle: 'House rules, penalty amounts & vacating notice policy',
                  icon: HgIcons.gavelDuotone,
                  iconColor: hg.advanceHold,
                  iconBg: hg.advanceHoldSoft,
                  onTap: () async {
                    await context.push('/settings/rules');
                    if (context.mounted) {
                      context.read<SettingsBloc>().add(const LoadSettings());
                    }
                  },
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'WhatsApp Reminder Templates',
                  subtitle: 'Customize 1-tap reminder, overdue & receipt templates',
                  icon: HgIcons.whatsappDuotone,
                  iconColor: hg.vacant,
                  iconBg: hg.vacantSoft,
                  onTap: () => context.push('/settings/templates'),
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'Onboarding & Property Setup Wizard',
                  subtitle: 'Re-run full property setup, floor layout & sharing tiers',
                  icon: HgIcons.magicWandDuotone,
                  iconColor: hg.brand,
                  iconBg: hg.brandSoft,
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Re-run Property Setup Wizard?'),
                        content: const Text(
                          'Submitting a new setup configuration will replace your current rooms, beds, residents, dues, and incidents. Do you want to open the Setup Wizard?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Continue to Setup'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && context.mounted) {
                      context.push('/setup');
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Group 3: Legal, Privacy & Local Data Controls
          const _SectionLabel('Legal, Privacy & Data Controls'),
          HgSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsRow(
                  title: 'Privacy Policy',
                  subtitle: 'On-device storage, permissions & OpenStreetMap disclosure',
                  icon: HgIcons.shieldCheckDuotone,
                  iconColor: hg.vacant,
                  iconBg: hg.vacantSoft,
                  onTap: () => context.push('/privacy'),
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'Terms & Conditions',
                  subtitle: 'Operational guidelines and local-first terms of use',
                  icon: HgIcons.receiptDuotone,
                  iconColor: hg.brand,
                  iconBg: hg.brandSoft,
                  onTap: () => context.push('/terms'),
                ),
                Divider(color: hg.border, height: 1, indent: 64),
                _SettingsRow(
                  title: 'Delete & Wipe All Local Data',
                  subtitle: 'Permanently erase all records and PIN from this device',
                  icon: HgIcons.trashDuotone,
                  iconColor: hg.danger,
                  iconBg: hg.dangerSoft,
                  isDanger: true,
                  onTap: () => _confirmWipeAllLocalData(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Local Data Guarantee Footer (Preserves expected test string)
          HgSurfaceCard(
            padding: const EdgeInsets.all(14),
            tonal: true,
            child: Row(
              children: [
                HgDuotoneBadge(
                  icon: HgIcons.shieldCheckDuotone,
                  color: hg.brand,
                  background: hg.brandSoft,
                  size: 36,
                  iconSize: 18,
                  radius: 10,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HostelGrid v1.0.0 • On-Device Data',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: hg.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'On-device data · Uninstalling permanently deletes local data · Made in India 🇮🇳',
                        style: TextStyle(fontSize: 11.5, color: hg.inkSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Logout Action
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              key: const Key('settings_logout_btn'),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Log Out?'),
                    content: const Text('Are you sure you want to log out of HostelGrid?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: hg.danger),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Log Out'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  AppRouter.isPinUnlockedThisSession = false;
                  if (sl.isRegistered<SharedPrefsService>()) {
                    await sl<SharedPrefsService>().setBool('is_logged_in', false);
                  }
                  if (context.mounted) {
                    context.go('/login');
                  }
                }
              },
              icon: Icon(HgIcons.signOut, color: hg.danger, size: 18),
              label: Text(
                'Log Out of HostelGrid',
                style: TextStyle(color: hg.danger, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: hg.dangerBorder),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmWipeAllLocalData(BuildContext context) async {
    final hg = context.hg;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wipe All Local Data?'),
        content: const Text(
          'This permanently deletes all property details, rooms, beds, residents, payment history, incidents, and your App PIN from this device.\n\nNote: Uninstalling the app also permanently deletes all local data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: hg.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Everything', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      AppRouter.isPinUnlockedThisSession = false;
      if (sl.isRegistered<DatabaseService>()) {
        await sl<DatabaseService>().wipeAllLocalData();
      }
      if (sl.isRegistered<SecureStorageService>()) {
        await sl<SecureStorageService>().clearPin();
      }
      if (sl.isRegistered<NotificationService>()) {
        await sl<NotificationService>().cancelAllNotifications();
      }
      if (sl.isRegistered<SharedPrefsService>()) {
        final prefs = sl<SharedPrefsService>();
        await prefs.setBool('is_setup_completed', false);
        await prefs.setBool('is_logged_in', false);
        await prefs.setBool('has_app_pin', false);
        await prefs.remove('default_security_deposit');
        await prefs.remove(WhatsAppService.keyPrefDue);
        await prefs.remove(WhatsAppService.keyPrefOverdue);
        await prefs.remove(WhatsAppService.keyPrefReceipt);
        await prefs.remove(WhatsAppService.keyPrefVacating);
        await prefs.remove(WhatsAppService.keyPrefComplaint);
      }
      if (sl.isRegistered<DashboardBloc>()) {
        sl<DashboardBloc>().add(const LoadDashboardMetrics());
      }
      if (sl.isRegistered<BedMatrixBloc>()) {
        sl<BedMatrixBloc>().add(const LoadBedMatrix());
      }
      if (sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('All local data has been permanently erased from this device.'),
            backgroundColor: hg.danger,
          ),
        );
        context.go('/login');
      }
    }
  }

  Widget _buildThemeRow(BuildContext context) {
    final hg = context.hg;
    final isDark = context.isDarkTheme;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, currentMode, _) {
        final (String label, PhosphorDuotoneIconData icon) = switch (currentMode) {
          ThemeMode.light => ('Light Theme', HgIcons.sunDuotone),
          ThemeMode.dark => ('Dark Theme', HgIcons.moonStarsDuotone),
          ThemeMode.system => (
              'System Default (${isDark ? "Dark active" : "Light active"})',
              HgIcons.deviceMobileDuotone,
            ),
        };
        return _SettingsRow(
          title: 'Theme & Display Mode',
          subtitle: label,
          icon: icon,
          iconColor: hg.brand,
          iconBg: hg.brandSoft,
          onTap: () => _showThemeSelectionSheet(context, currentMode),
        );
      },
    );
  }

  void _showThemeSelectionSheet(BuildContext context, ThemeMode currentMode) {
    showHgModalSheet(
      context: context,
      builder: (ctx) {
        final hg = ctx.hg;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Choose Theme Mode',
                      style: AppTheme.display(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: hg.inkSecondary),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ThemePreviewCard(
                        title: 'System Default',
                        caption: 'Auto',
                        value: ThemeMode.system,
                        groupValue: currentMode,
                        isSplit: true,
                        isDarkPreview: false,
                        onSelect: () => _applyThemeMode(ctx, ThemeMode.system),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemePreviewCard(
                        title: 'Light Theme',
                        caption: 'Crisp Teal',
                        value: ThemeMode.light,
                        groupValue: currentMode,
                        isSplit: false,
                        isDarkPreview: false,
                        onSelect: () => _applyThemeMode(ctx, ThemeMode.light),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemePreviewCard(
                        title: 'Dark Theme',
                        caption: 'Deep Teal',
                        value: ThemeMode.dark,
                        groupValue: currentMode,
                        isSplit: false,
                        isDarkPreview: true,
                        onSelect: () => _applyThemeMode(ctx, ThemeMode.dark),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _applyThemeMode(BuildContext ctx, ThemeMode mode) async {
    HapticFeedback.selectionClick();
    Navigator.pop(ctx);
    await AppTheme.setThemeMode(
      mode,
      sl.isRegistered<SharedPrefsService>() ? sl<SharedPrefsService>() : null,
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  final String title;
  final String caption;
  final ThemeMode value;
  final ThemeMode groupValue;
  final bool isSplit;
  final bool isDarkPreview;
  final VoidCallback onSelect;

  const _ThemePreviewCard({
    required this.title,
    required this.caption,
    required this.value,
    required this.groupValue,
    required this.isSplit,
    required this.isDarkPreview,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final selected = value == groupValue;

    Widget previewHalf({required bool dark}) {
      final canvas = dark ? const Color(0xFF081113) : const Color(0xFFF6FAF9);
      final card = dark ? const Color(0xFF0F1A1D) : Colors.white;
      final line = dark ? const Color(0xFF1E3238) : const Color(0xFFDCE8E5);
      return Container(
        color: canvas,
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 16,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: dark
                      ? const [Color(0xFF0A3D38), Color(0xFF0F625A)]
                      : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                ),
                border: Border.all(
                  color: const Color(0xFF5EEAD4).withValues(alpha: 0.45),
                  width: 0.7,
                ),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: line, width: 0.8),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return HgPressable(
      onTap: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? hg.brandSoft : hg.surfaceTonal,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? hg.brand : hg.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 62,
                child: isSplit
                    ? Row(
                        children: [
                          Expanded(child: previewHalf(dark: false)),
                          Expanded(child: previewHalf(dark: true)),
                        ],
                      )
                    : previewHalf(dark: isDarkPreview),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? hg.brand : hg.ink,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(HgIcons.checkCircle, size: 12, color: hg.brand),
                  const SizedBox(width: 3),
                ],
                Text(
                  caption,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? hg.brand : hg.inkMuted,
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

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: context.hg.inkSecondary,
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final PhosphorDuotoneIconData icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback onTap;
  final bool isDanger;

  const _SettingsRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            HgDuotoneBadge(
              icon: icon,
              color: iconColor,
              background: iconBg,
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
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isDanger ? hg.danger : hg.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: hg.inkSecondary,
                      height: 1.32,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(HgIcons.caretRight, color: hg.inkMuted, size: 14),
          ],
        ),
      ),
    );
  }
}
