import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../di/injection_container.dart';
import '../services/database_service.dart';
import '../services/privacy_mask_controller.dart';
import '../services/whatsapp_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/app_currency.dart';
import '../utils/app_date.dart';
import '../../features/bed_matrix/domain/bed_status_policy.dart';
import 'hg_modal_sheet.dart';
import 'hg_shift_handover_sheet.dart';
import 'hg_upi_qr_sheet.dart';

enum SpotlightHitKind { resident, bed, due, log, command }

class SpotlightHit {
  final SpotlightHitKind kind;
  final String id;
  final String title;
  final String subtitle;
  final String badgeText;
  final String? actionLabel;
  final Map<String, dynamic> payload;

  const SpotlightHit({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    this.actionLabel,
    this.payload = const {},
  });
}

class SpotlightSearchEngine {
  SpotlightSearchEngine._();

  static List<SpotlightHit> search({
    required String query,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> userLogs,
    int maxPerGroup = 4,
  }) {
    final q = query.trim().toLowerCase();
    final roomById = <String, Map<String, dynamic>>{
      for (final r in rooms) (r['id'] as String? ?? ''): r,
    };
    final unpaidByResident = <String, double>{};
    for (final d in dues) {
      if ((d['status'] as String? ?? '').toLowerCase() != 'paid') {
        final rId = (d['resident_id'] as String? ?? '').trim();
        final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
        if (rId.isNotEmpty) {
          unpaidByResident[rId] = (unpaidByResident[rId] ?? 0.0) + amt;
        }
      }
    }

    final hits = <SpotlightHit>[];

    // 1. Quick Commands (always matched on empty or keyword)
    const commands = <(String, String, String, String, String)>[
      ('cmd_twin', 'Building Digital Twin', '4-lens X-Ray floor heatmap', 'twin building map heatmap x-ray floor', '/building-twin'),
      ('cmd_rev', 'Monthly Revenue & Health', 'Collections, score & 30-day forecast', 'revenue income health score forecast simulator', '/revenue'),
      ('cmd_avail', 'Spot Bed Availability', 'Match walk-ins by sharing & roommates', 'availability vacant bed match walkin brochure', '/availability'),
      ('cmd_admit', 'Admit Walk-in Resident', '60-second guided admission form', 'admit admission walkin new resident check in', '/admission'),
      ('cmd_vac', '15-Day Vacating Pipeline', 'Notice exits & deposit settlement', 'vacating notice checkout exit settlement', '/vacating'),
      ('cmd_shift', 'Daily Shift Handover', 'Compose WhatsApp summary for owner', 'shift handover digest summary report whatsapp', 'action:shift'),
      ('cmd_mask', 'Toggle Privacy Mask', 'Hide or show Rupee totals at front desk', 'privacy mask hide amounts discreet blur', 'action:mask'),
    ];

    int cmdCount = 0;
    for (final c in commands) {
      if (q.isEmpty ||
          c.$2.toLowerCase().contains(q) ||
          c.$3.toLowerCase().contains(q) ||
          c.$4.contains(q)) {
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.command,
          id: c.$1,
          title: c.$2,
          subtitle: c.$3,
          badgeText: 'Action',
          actionLabel: 'Open',
          payload: {'route': c.$5},
        ));
        cmdCount++;
        if (q.isEmpty && cmdCount >= 4) break;
      }
    }

    if (q.isEmpty) {
      // Show top 3 highest unpaid dues as immediate smart suggestions
      final unpaid = dues
          .where((d) => (d['status'] as String? ?? '').toLowerCase() != 'paid')
          .toList()
        ..sort((a, b) =>
            ((b['amount'] as num?)?.toDouble() ?? 0.0)
                .compareTo((a['amount'] as num?)?.toDouble() ?? 0.0));
      for (final d in unpaid.take(3)) {
        final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.due,
          id: d['id'] as String? ?? '',
          title: d['resident_name'] as String? ?? 'Resident',
          subtitle:
              'Room ${d['room_number'] ?? ''} Bed ${d['bed_label'] ?? ''} Due ${AppDate.display(d['due_date'] as String?)}',
          badgeText: AppCurrency.format(amt),
          actionLabel: 'UPI QR',
          payload: d,
        ));
      }
      return hits;
    }

    // 2. Residents
    int resCount = 0;
    for (final r in residents) {
      final bedId = (r['bed_id'] as String? ?? '').trim();
      if (bedId.isEmpty) continue;
      final name = (r['name'] as String? ?? '').trim();
      final phone = (r['phone'] as String? ?? '').trim();
      final occ = (r['occupation'] as String? ?? '').trim();
      final comp = (r['company'] as String? ?? '').trim();
      final room = roomById[r['room_id'] as String? ?? ''];
      final roomNum = (room?['room_number'] as String? ?? '').trim();
      final hay = '$name $phone $roomNum $occ $comp'.toLowerCase();
      if (hay.contains(q)) {
        final owed = unpaidByResident[r['id'] as String? ?? ''] ?? 0.0;
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.resident,
          id: r['id'] as String? ?? '',
          title: name,
          subtitle: roomNum.isNotEmpty
              ? 'Room $roomNum ${comp.isNotEmpty ? "($comp)" : occ}'
              : phone,
          badgeText: owed > 0 ? '${AppCurrency.compact(owed)} due' : 'Clear',
          actionLabel: 'WhatsApp',
          payload: {...r, 'room_number': roomNum},
        ));
        resCount++;
        if (resCount >= maxPerGroup) break;
      }
    }

    // 3. Rooms & Beds
    int bedCount = 0;
    for (final b in beds) {
      final room = roomById[b['room_id'] as String? ?? ''];
      if (room == null) continue;
      final roomNum = (room['room_number'] as String? ?? '').trim();
      final bedLabel = (b['bed_label'] as String? ?? '').trim();
      final status = (b['status'] as String? ?? '').toLowerCase().trim();
      final sharing = (room['sharing_type'] as num?)?.toInt() ?? 2;
      final isAc = (room['is_ac'] as num?)?.toInt() == 1;
      final rent = (room['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      final isVacant =
          (status == 'available' || status == 'vacant') &&
          (b['resident_id'] as String? ?? '').isEmpty;
      final hay =
          'room $roomNum bed $bedLabel $status ${isVacant ? "vacant available empty" : ""} $sharing-share ${sharing}share ${isAc ? "ac" : "non-ac"}'
              .toLowerCase();
      final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
      if (tokens.every((t) => hay.contains(t))) {
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.bed,
          id: b['id'] as String? ?? '',
          title: 'Bed $bedLabel (Room $roomNum)',
          subtitle:
              '$sharing-Share ${isAc ? "AC" : "Non-AC"} Rent ${AppCurrency.format(rent)}/mo',
          badgeText: isVacant
              ? 'Vacant'
              : (BedStatusPolicy.isVacating(status)
                  ? 'Vacating'
                  : (BedStatusPolicy.isAdvanceHold(status)
                      ? 'Held'
                      : 'Occupied')),
          actionLabel: isVacant ? 'Admit' : 'Matrix',
          payload: {...b, 'room_number': roomNum, 'is_vacant': isVacant},
        ));
        bedCount++;
        if (bedCount >= maxPerGroup) break;
      }
    }

    // 4. Pending Dues
    int dueCount = 0;
    for (final d in dues) {
      final status = (d['status'] as String? ?? '').toLowerCase().trim();
      if (status == 'paid') continue;
      final name = (d['resident_name'] as String? ?? '').trim();
      final roomNum = (d['room_number'] as String? ?? '').trim();
      final bedLabel = (d['bed_label'] as String? ?? '').trim();
      final ptp = (d['ptp_date'] as String? ?? '').trim();
      final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
      final hay =
          '$name $roomNum $bedLabel unpaid overdue due breach ${ptp.isNotEmpty ? "ptp promised" : ""}'
              .toLowerCase();
      if (hay.contains(q)) {
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.due,
          id: d['id'] as String? ?? '',
          title: name,
          subtitle: 'Room $roomNum Bed $bedLabel Due ${AppDate.display(d['due_date'] as String?)}',
          badgeText: AppCurrency.format(amt),
          actionLabel: 'UPI QR',
          payload: d,
        ));
        dueCount++;
        if (dueCount >= maxPerGroup) break;
      }
    }

    // 5. Open User Logs
    int logCount = 0;
    for (final l in userLogs) {
      if ((l['status'] as String? ?? '').toLowerCase() == 'resolved') continue;
      final title = (l['title'] as String? ?? '').trim();
      final cat = (l['category'] as String? ?? '').trim();
      final roomNum = (l['room_number'] as String? ?? '').trim();
      final pri = (l['priority'] as String? ?? 'Normal').trim();
      final hay = '$title $cat $roomNum $pri log issue complaint maintenance'.toLowerCase();
      if (hay.contains(q)) {
        hits.add(SpotlightHit(
          kind: SpotlightHitKind.log,
          id: l['id'] as String? ?? '',
          title: title.isNotEmpty ? title : cat,
          subtitle: roomNum.isNotEmpty ? 'Room $roomNum ($cat)' : cat,
          badgeText: pri,
          actionLabel: 'Inspect',
          payload: l,
        ));
        logCount++;
        if (logCount >= maxPerGroup) break;
      }
    }

    return hits;
  }
}

/// Opens the Instant Offline Global Spotlight Command Palette (D1).
Future<void> showHgSpotlightSearchSheet(BuildContext context) async {
  if (!sl.isRegistered<DatabaseService>()) return;
  final db = sl<DatabaseService>();
  final props = await db.getProperties();
  final propName =
      props.isNotEmpty ? (props.first['name'] as String? ?? 'Hostel') : 'Hostel';
  final propUpi =
      props.isNotEmpty ? (props.first['upi_id'] as String? ?? '') : '';
  final residents = await db.getResidents();
  final rooms = await db.getRooms();
  final beds = await db.getBeds();
  final dues = await db.getDues();
  final logs = await db.getUserLogs();

  if (!context.mounted) return;
  await showHgModalSheet<void>(
    context: context,
    builder: (sheetCtx) => _SpotlightPaletteBody(
      parentContext: context,
      propertyName: propName,
      propertyUpi: propUpi,
      residents: residents,
      rooms: rooms,
      beds: beds,
      dues: dues,
      userLogs: logs,
    ),
  );
}

class _SpotlightPaletteBody extends StatefulWidget {
  final BuildContext parentContext;
  final String propertyName;
  final String propertyUpi;
  final List<Map<String, dynamic>> residents;
  final List<Map<String, dynamic>> rooms;
  final List<Map<String, dynamic>> beds;
  final List<Map<String, dynamic>> dues;
  final List<Map<String, dynamic>> userLogs;

  const _SpotlightPaletteBody({
    required this.parentContext,
    required this.propertyName,
    required this.propertyUpi,
    required this.residents,
    required this.rooms,
    required this.beds,
    required this.dues,
    required this.userLogs,
  });

  @override
  State<_SpotlightPaletteBody> createState() => _SpotlightPaletteBodyState();
}

class _SpotlightPaletteBodyState extends State<_SpotlightPaletteBody> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _runHit(SpotlightHit hit) {
    HapticFeedback.selectionClick();
    final nav = Navigator.of(context);
    switch (hit.kind) {
      case SpotlightHitKind.command:
        final route = hit.payload['route'] as String? ?? '/';
        nav.pop();
        if (route == 'action:shift') {
          showHgShiftHandoverSheet(widget.parentContext);
        } else if (route == 'action:mask') {
          PrivacyMaskController.toggle();
        } else if (widget.parentContext.mounted) {
          widget.parentContext.push(route);
        }
        break;
      case SpotlightHitKind.resident:
        nav.pop();
        final phone = hit.payload['phone'] as String? ?? '';
        if (phone.isNotEmpty && sl.isRegistered<WhatsAppService>()) {
          sl<WhatsAppService>().sendDirect(
            rawPhone: phone,
            message:
                'Hi ${hit.title}, reaching out from ${widget.propertyName}.',
            context: widget.parentContext,
          );
        } else if (widget.parentContext.mounted) {
          widget.parentContext.push('/residents');
        }
        break;
      case SpotlightHitKind.bed:
        nav.pop();
        if (!widget.parentContext.mounted) return;
        if (hit.payload['is_vacant'] == true) {
          widget.parentContext.push('/admission?bedId=${hit.id}');
        } else {
          widget.parentContext.go('/matrix');
        }
        break;
      case SpotlightHitKind.due:
        nav.pop();
        if (!widget.parentContext.mounted) return;
        if (widget.propertyUpi.trim().isNotEmpty) {
          showHgUpiQrDeskSheet(
            context: widget.parentContext,
            upiId: widget.propertyUpi,
            propertyName: widget.propertyName,
            residentName: hit.payload['resident_name'] as String? ?? hit.title,
            roomNumber: hit.payload['room_number'] as String? ?? '',
            bedLabel: hit.payload['bed_label'] as String? ?? '',
            amount: (hit.payload['amount'] as num?)?.toDouble() ?? 0.0,
            note: hit.payload['month_label'] as String? ?? 'Hostel Rent',
          );
        } else {
          widget.parentContext.go('/dues?dueId=${hit.id}');
        }
        break;
      case SpotlightHitKind.log:
        nav.pop();
        if (widget.parentContext.mounted) {
          widget.parentContext.go('/incidents?logId=${hit.id}');
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final hits = SpotlightSearchEngine.search(
      query: _query,
      residents: widget.residents,
      rooms: widget.rooms,
      beds: widget.beds,
      dues: widget.dues,
      userLogs: widget.userLogs,
    );

    const quickPrompts = ['Vacant AC', 'Overdue', 'Building Twin', 'Log'];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search input capsule
            Container(
              decoration: BoxDecoration(
                color: hg.surfaceTonal,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hg.brand.withValues(alpha: 0.35)),
              ),
              child: TextField(
                key: const ValueKey('spotlightSearchField'),
                controller: _ctrl,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: hg.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'Search resident, room, vacant bed, or action...',
                  hintStyle: TextStyle(fontSize: 13.5, color: hg.inkMuted),
                  prefixIcon: Icon(
                    Icons.bolt_rounded,
                    color: hg.brand,
                    size: 20,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded,
                              size: 18, color: hg.inkMuted),
                          onPressed: () {
                            _ctrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Quick filter starter pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickPrompts.map((p) {
                  final sel = _query.toLowerCase() == p.toLowerCase();
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _ctrl.text = sel ? '' : p;
                        setState(() => _query = _ctrl.text);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 5.5),
                        decoration: BoxDecoration(
                          color: sel ? hg.brand : hg.surfaceTonal,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: sel ? hg.brand : hg.border,
                          ),
                        ),
                        child: Text(
                          p,
                          style: AppTheme.display(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sel ? hg.onBrand : hg.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),

            // Results list
            Flexible(
              child: hits.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          'No matching residents, rooms, or dues for "$_query"',
                          style: TextStyle(fontSize: 13, color: hg.inkMuted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: hits.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (ctx, i) {
                        final h = hits[i];
                        final (icon, accent, soft) = switch (h.kind) {
                          SpotlightHitKind.resident => (
                              Icons.person_rounded,
                              hg.occupied,
                              hg.occupiedSoft,
                            ),
                          SpotlightHitKind.bed => (
                              Icons.bed_rounded,
                              hg.vacant,
                              hg.vacantSoft,
                            ),
                          SpotlightHitKind.due => (
                              Icons.account_balance_wallet_rounded,
                              hg.danger,
                              hg.dangerSoft,
                            ),
                          SpotlightHitKind.log => (
                              Icons.build_rounded,
                              hg.warning,
                              hg.warningSoft,
                            ),
                          SpotlightHitKind.command => (
                              Icons.bolt_rounded,
                              hg.brand,
                              hg.brandSoft,
                            ),
                        };

                        return InkWell(
                          key: ValueKey('spotlight_hit_${h.id}'),
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _runHit(h),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: hg.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: soft,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(icon, size: 18, color: accent),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        h.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.display(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: hg.ink,
                                        ),
                                      ),
                                      Text(
                                        h.subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.2,
                                          color: hg.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: soft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        h.kind == SpotlightHitKind.due
                                            ? PrivacyMaskController.money(
                                                h.badgeText)
                                            : h.badgeText,
                                        style: AppTheme.display(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: accent,
                                          tabular: true,
                                        ),
                                      ),
                                    ),
                                    if (h.actionLabel != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        h.actionLabel!,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: hg.brand,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
