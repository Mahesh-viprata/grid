import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../domain/entities/spot_availability_item.dart';
import '../../domain/services/roommate_match_engine.dart';

/// Opens the Instant Vacancy Pitch Card & WhatsApp Brochure Sheet (Wave F3).
/// Composes a live sharing-tier availability brochure from SQLite so wardens
/// can respond to walk-in or parent WhatsApp inquiries in 1 tap.
Future<void> showHgVacancyBrochureSheet({
  required BuildContext context,
  required List<SpotAvailabilityItem> items,
}) async {
  String propName = 'HostelGrid PG';
  String address = '';
  String phone = '';
  double? deposit;

  if (sl.isRegistered<DatabaseService>()) {
    final props = await sl<DatabaseService>().getProperties();
    if (props.isNotEmpty) {
      final p = props.first;
      propName = (p['name'] as String? ?? propName).trim();
      final parts = [
        (p['address'] as String? ?? '').trim(),
        (p['city'] as String? ?? '').trim(),
      ].where((s) => s.isNotEmpty).toList();
      address = parts.join(', ');
      phone = (p['phone'] as String? ?? '').trim();
    }
  }
  if (sl.isRegistered<SharedPrefsService>()) {
    final prefs = sl<SharedPrefsService>();
    final rawStr = prefs.getString('default_security_deposit');
    deposit = (rawStr != null ? double.tryParse(rawStr) : null) ??
        prefs.getInt('default_security_deposit')?.toDouble();
  }

  final tiers = VacancyBrochureBuilder.summarizeTiers(items);
  final text = VacancyBrochureBuilder.composeWhatsAppBrochure(
    propertyName: propName,
    items: items,
    address: address,
    phone: phone,
    defaultDeposit: deposit,
  );

  if (!context.mounted) return;
  await showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final hg = sheetCtx.hg;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: hg.isDark
                      ? const [Color(0xFF0D4E49), Color(0xFF0A2E2C)]
                      : const [Color(0xFF0B6E66), Color(0xFF0FA396)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Vacancy Pitch Card',
                    key: const ValueKey('vacancyBrochureTitle'),
                    style: AppTheme.display(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$propName · ${items.length} available bed${items.length == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.86),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (tiers.isNotEmpty)
              ...tiers.map((t) {
                final rentRange = t.minRent == t.maxRent
                    ? '${AppCurrency.format(t.minRent)}/mo'
                    : '${AppCurrency.format(t.minRent)}–${AppCurrency.format(t.maxRent)}';
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: hg.brandSoft,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '${t.sharingType}-Share ${t.isAc ? "AC" : "Non-AC"}',
                          style: AppTheme.display(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: hg.brand,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${t.readyCount} ready${t.soonCount > 0 ? " · ${t.soonCount} soon" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: hg.inkSecondary,
                          ),
                        ),
                      ),
                      Text(
                        rentRange,
                        style: AppTheme.display(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: hg.ink,
                          tabular: true,
                        ),
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: hg.isDark
                    ? const Color(0xFF0E2920)
                    : const Color(0xFFDCF8C6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hg.isDark
                      ? const Color(0xFF1F5441)
                      : const Color(0xFFB7E59D),
                ),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: hg.isDark ? hg.ink : const Color(0xFF111B21),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.of(sheetCtx).showSnackBar(
                          SnackBar(
                            content: const Text('Vacancy pitch copied'),
                            backgroundColor: hg.brand,
                          ),
                        );
                      },
                      icon: const Icon(HgIcons.copy, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Copy Pitch'),
                      ),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      key: const ValueKey('shareVacancyWhatsAppBtn'),
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        Navigator.of(sheetCtx).pop();
                        if (sl.isRegistered<WhatsAppService>()) {
                          await sl<WhatsAppService>().shareText(
                            message: text,
                            context: context,
                          );
                        }
                      },
                      icon: const Icon(HgIcons.whatsapp, size: 17),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Share on WhatsApp'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
