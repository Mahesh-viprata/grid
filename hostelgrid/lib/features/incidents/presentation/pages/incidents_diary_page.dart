import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../../core/widgets/hg_ticket_card.dart';
import '../../../../core/widgets/hg_whatsapp_sheet.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/form_helpers.dart';
import '../../domain/incident_helpers.dart';
import '../../domain/record_archive.dart';
import '../../domain/user_log_helpers.dart';

class IncidentsDiaryPage extends StatefulWidget {
  final String? initialLogId;
  final String? initialTab;
  const IncidentsDiaryPage({super.key, this.initialLogId, this.initialTab});

  @override
  State<IncidentsDiaryPage> createState() => _IncidentsDiaryPageState();
}

class _IncidentsDiaryPageState extends State<IncidentsDiaryPage> {
  List<Map<String, dynamic>> _incidents = [];
  List<Map<String, dynamic>> _houseRules = [];
  List<Map<String, dynamic>> _userLogs = [];
  List<Map<String, dynamic>> _rooms = [];
  Map<String, List<Map<String, dynamic>>> _residentsByRoom = {};
  bool _isLoading = true;

  // 2-Tier Log Tier: 0 = Incident Logs, 1 = User Logs (default to 1)
  int _selectedLogTier = 1;
  String _userLogFilter =
      'all'; // all, power_water, fan_geyser, cleaning, food

  // User Logs location filter: floor -> room -> resident
  int? _filterFloor;
  String? _filterRoomId;
  String? _filterResidentId;

  // Both tabs: the working list shows only Active records (Open + In Progress)
  // from every month; Resolved records live in a month-by-month archive.
  bool _incidentShowResolved = false;
  String _incidentActiveFilter = 'all'; // all | Open | In Progress
  String? _incidentArchiveMonth; // null = newest month with resolved records
  bool _userLogShowResolved = false;
  String? _userLogArchiveMonth;
  bool _refreshing = false; // in-place reload after a change

  @override
  void initState() {
    super.initState();
    if (widget.initialTab == 'incidents') {
      _selectedLogTier = 0;
    } else {
      _selectedLogTier = 1;
    }
    _loadData();
  }

  Future<void> _loadData() async {
    // Full-screen spinner only on the first load; later reloads (after a
    // resolve / edit) refresh in place so the owner keeps their place, with a
    // small spinner in the app bar while the refresh runs.
    if (!_isLoading && mounted) setState(() => _refreshing = true);
    try {
      final db = sl<DatabaseService>();
      final incidents = await db.getIncidents();
      final residents = await db.getResidents();
      final rules = await db.getHouseRules();
      final userLogs = await db.getUserLogs();
      final rooms = await db.getRooms();
      final beds = await db.getBeds();
      final byRoom = UserLogHelpers.residentsByRoom(residents, beds);

      if (mounted) {
        setState(() {
          _incidents = incidents;
          _houseRules = rules;
          _userLogs = userLogs;
          _rooms = rooms;
          _residentsByRoom = byRoom;
          // Drop filter selections that no longer exist (room removed, resident vacated).
          if (_filterRoomId != null &&
              !rooms.any((r) => r['id'] == _filterRoomId)) {
            _filterRoomId = null;
            _filterResidentId = null;
          }
          if (_filterFloor != null &&
              !UserLogHelpers.floorsOf(rooms).contains(_filterFloor)) {
            _filterFloor = null;
            _filterRoomId = null;
            _filterResidentId = null;
          }
          if (_filterResidentId != null &&
              !(byRoom[_filterRoomId] ?? const []).any(
                (r) => r['id'] == _filterResidentId,
              )) {
            _filterResidentId = null;
          }
          _isLoading = false;
          _refreshing = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _refreshing = false;
        });
      }
    }
  }

  void _openLogIncidentModal({Map<String, dynamic>? existing}) {
    final notesController = TextEditingController();
    final fineController = TextEditingController();

    final availableCategories = <String>[];
    if (_houseRules.isNotEmpty) {
      for (final r in _houseRules.where(
        (r) => r['is_enabled'] == 1 || r['is_enabled'] == true,
      )) {
        final title = r['title'] as String;
        final fine = (r['fine_amount'] as num?)?.toDouble() ?? 0.0;
        final label = fine > 0 ? '$title (₹${fine.toInt()})' : title;
        if (!availableCategories.contains(label)) {
          availableCategories.add(label);
        }
      }
    }
    if (availableCategories.isEmpty) {
      availableCategories.addAll([
        'Linen & Bed Damage (₹500)',
        'Smoking / Liquor in Premises (₹1,000)',
        'Heaters & Induction Cooking (₹500)',
        'Late Curfew Entry (10:30 PM)',
        'Short Vacating Notice (<15 Days)',
        'Noise / Roommate Dispute',
        'Property / Wall Damage',
      ]);
    }

    String category = availableCategories.first;

    String severity = 'Medium';
    String actionTaken = 'Verbal Warning';
    int? selectedFloor;
    String? selectedRoomId;
    var selectedResidentIds = <String>{};

    // Pre-fill the penalty of the rule selected by default.
    final firstRule = _houseRules.firstWhere(
      (r) =>
          category.toLowerCase().contains((r['title'] as String).toLowerCase()),
      orElse: () => <String, dynamic>{},
    );
    final firstFine = (firstRule['fine_amount'] as num?)?.toDouble() ?? 0.0;
    if (firstFine > 0) {
      fineController.text = firstFine.toInt().toString();
      actionTaken = '₹${firstFine.toInt()} Penalty Levied';
    }

    // Edit mode: start from the saved record (location, rule, fine, action, notes).
    final isEdit = existing != null;
    final originalResidentId = existing?['resident_id'] as String?;
    if (isEdit) {
      final savedCategory = existing['category'] as String? ?? category;
      if (!availableCategories.contains(savedCategory)) {
        availableCategories.insert(0, savedCategory);
      }
      category = savedCategory;
      final savedSeverity = existing['severity'] as String? ?? 'Medium';
      severity =
          const ['Low', 'Medium', 'High', 'Critical'].contains(savedSeverity)
          ? savedSeverity
          : 'Medium';
      final savedFine = (existing['fine_amount'] as num?)?.toDouble() ?? 0.0;
      fineController.text = savedFine > 0 ? savedFine.toInt().toString() : '';
      actionTaken = existing['action_taken'] as String? ?? 'Verbal Warning';
      notesController.text = existing['notes'] as String? ?? '';
      final savedRoomId = _incidentRoomId(existing);
      if (savedRoomId != null) {
        selectedRoomId = savedRoomId;
        final savedRoom = _rooms.firstWhere((r) => r['id'] == savedRoomId);
        selectedFloor = (savedRoom['floor_number'] as num?)?.toInt();
      }
    }
    final originalRoomId = selectedRoomId;

    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.hg.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final hgModal = modalCtx.hg;
            final floors = UserLogHelpers.floorsOf(_rooms);
            final floorNow = selectedFloor;
            final roomsOnFloor = floorNow == null
                ? <Map<String, dynamic>>[]
                : UserLogHelpers.roomsOnFloor(_rooms, floorNow);
            final roomIdNow = selectedRoomId;
            final roomResidents = roomIdNow == null
                ? <Map<String, dynamic>>[]
                : (_residentsByRoom[roomIdNow] ?? <Map<String, dynamic>>[]);
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 12,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: hgModal.borderStrong,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          HgDuotoneBadge(
                            icon: HgIcons.shieldWarningDuotone,
                            color: hgModal.danger,
                            background: hgModal.dangerSoft,
                            borderColor: hgModal.dangerBorder,
                            size: 38,
                            iconSize: 19,
                            radius: 11,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              isEdit
                                  ? 'Edit Rule Infraction'
                                  : 'Log Rule Infraction',
                              style: AppTheme.display(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: hgModal.ink,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 20, color: hgModal.inkSecondary),
                            onPressed: () => Navigator.pop(modalCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Location: Floor -> Room -> Residents (same flow as User Complaints)
                      Text(
                        'Where did it happen? *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hgModal.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_rooms.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'No rooms are configured yet. Add floors and rooms first.',
                            style: TextStyle(
                              fontSize: 12,
                              color: hgModal.danger,
                            ),
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              key: const ValueKey('incFloorDropdown'),
                              initialValue: selectedFloor,
                              isExpanded: true,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              decoration: const InputDecoration(
                                labelText: 'Floor *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: floors
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(
                                        UserLogHelpers.floorLabel(f),
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              validator: (v) =>
                                  v == null ? 'Select a floor' : null,
                              onChanged: (v) => setModalState(() {
                                selectedFloor = v;
                                selectedRoomId = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'incRoomDropdown_${floorNow ?? 'none'}',
                              ),
                              initialValue: selectedRoomId,
                              isExpanded: true,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              decoration: const InputDecoration(
                                labelText: 'Room *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: roomsOnFloor
                                  .map(
                                    (r) => DropdownMenuItem(
                                      value: r['id'] as String,
                                      child: Text(
                                        'Room ${r['room_number']}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              validator: (v) =>
                                  v == null ? 'Select a room' : null,
                              onChanged: floorNow == null
                                  ? null
                                  : (v) =>
                                        setModalState(() => selectedRoomId = v),
                            ),
                          ),
                        ],
                      ),
                      if (roomIdNow != null) ...[
                        const SizedBox(height: 10),
                        FormField<Set<String>>(
                          key: ValueKey('incResidents_$roomIdNow'),
                          initialValue:
                              (isEdit &&
                                  roomIdNow == originalRoomId &&
                                  originalResidentId != null &&
                                  roomResidents.any(
                                    (r) => r['id'] == originalResidentId,
                                  ))
                              ? <String>{originalResidentId}
                              : const <String>{},
                          validator: (v) => (v == null || v.isEmpty)
                              ? (roomResidents.isEmpty
                                    ? 'No residents in this room to log against'
                                    : 'Select at least one resident')
                              : null,
                          onSaved: (v) => selectedResidentIds = v ?? <String>{},
                          builder: (state) {
                            final selected = state.value ?? <String>{};
                            final allIds = roomResidents
                                .map((r) => r['id'] as String)
                                .toSet();
                            final allSelected =
                                allIds.isNotEmpty &&
                                selected.containsAll(allIds);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isEdit
                                            ? 'Resident *'
                                            : 'Residents involved *',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: hgModal.inkSecondary,
                                        ),
                                      ),
                                    ),
                                    if (!isEdit && roomResidents.length > 1)
                                      TextButton(
                                        key: const ValueKey(
                                          'incSelectAllResidents',
                                        ),
                                        onPressed: () => state.didChange(
                                          allSelected ? <String>{} : allIds,
                                        ),
                                        child: Text(
                                          allSelected
                                              ? 'Clear all'
                                              : 'Select all',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                ),
                                if (roomResidents.isEmpty)
                                  Text(
                                    'No residents are staying in this room right now.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: hgModal.inkMuted,
                                    ),
                                  )
                                else ...[
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: roomResidents.map((r) {
                                      final rid = r['id'] as String;
                                      final isChosen = selected.contains(rid);
                                      return FilterChip(
                                        key: ValueKey('incResident_$rid'),
                                        showCheckmark: false,
                                        label: Text(
                                          r['name'] as String? ?? 'Resident',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isChosen ? Colors.white : hgModal.ink,
                                            fontWeight: isChosen ? FontWeight.w700 : FontWeight.w500,
                                          ),
                                        ),
                                        selected: isChosen,
                                        selectedColor: hgModal.danger,
                                        backgroundColor: hgModal.surfaceTonal,
                                        side: BorderSide(color: isChosen ? hgModal.danger : hgModal.border),
                                        onSelected: (on) {
                                          final next = isEdit
                                              ? <String>{}
                                              : <String>{...selected};
                                          on ? next.add(rid) : next.remove(rid);
                                          state.didChange(next);
                                        },
                                      );
                                    }).toList(),
                                  ),
                                  if (selected.length > 1)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4, left: 2),
                                      child: Text(
                                        'A separate record (and fine) is created for each selected resident.',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: hgModal.inkMuted,
                                        ),
                                      ),
                                    ),
                                ],
                                if (state.hasError)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 6,
                                      left: 4,
                                    ),
                                    child: Text(
                                      state.errorText!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: hgModal.danger,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 12),

                      // Category Dropdown
                      Text(
                        'Infraction Category *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hgModal.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: availableCategories.contains(category)
                            ? category
                            : availableCategories.first,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: availableCategories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  c,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() {
                              category = val;
                              final matchedRule = _houseRules.firstWhere(
                                (r) => val.toLowerCase().contains(
                                  (r['title'] as String).toLowerCase(),
                                ),
                                orElse: () => <String, dynamic>{},
                              );
                              if (matchedRule.isNotEmpty &&
                                  (matchedRule['fine_amount'] as num?) !=
                                      null) {
                                final fineVal =
                                    (matchedRule['fine_amount'] as num)
                                        .toDouble();
                                if (fineVal > 0) {
                                  fineController.text = fineVal
                                      .toInt()
                                      .toString();
                                  actionTaken =
                                      '₹${fineVal.toInt()} Penalty Levied';
                                } else {
                                  fineController.clear();
                                  actionTaken = 'Verbal Warning';
                                }
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Severity & Action
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Severity Level',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: hgModal.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  initialValue: severity,
                                  decoration: const InputDecoration(
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'Low',
                                      child: Text('Low'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Medium',
                                      child: Text('Medium'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'High',
                                      child: Text('High'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Critical',
                                      child: Text('Critical'),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      setModalState(() => severity = val);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Fine Amount (₹) [Optional]',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: hgModal.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  key: const ValueKey('incFine'),
                                  controller: fineController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Fine (₹)',
                                    hintText: '0 for no fine',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    prefixIcon: Icon(
                                      Icons.currency_rupee_rounded,
                                      size: 16,
                                    ),
                                  ),
                                  onChanged: (val) {
                                    final numVal =
                                        double.tryParse(val.trim()) ?? 0.0;
                                    setModalState(() {
                                      if (numVal > 0) {
                                        actionTaken =
                                            '₹${numVal.toInt()} Penalty Levied';
                                      } else {
                                        actionTaken = 'Verbal Warning';
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Action Taken
                      Text(
                        'Action Taken',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hgModal.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        key: ValueKey('incAction_$actionTaken'),
                        initialValue: actionTaken,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items:
                            <String>{
                                  'Verbal Warning',
                                  'Written Warning',
                                  '₹500 Penalty Levied',
                                  '₹1,000 Penalty Levied',
                                  'Deposit Forfeit Alert',
                                  actionTaken,
                                }
                                .map(
                                  (a) => DropdownMenuItem(
                                    value: a,
                                    child: Text(a),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => actionTaken = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Notes & Details
                      TextFormField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Infraction Notes & Evidence',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final form = formKey.currentState!;
                            if (!form.validate()) {
                              scrollToFirstFormError(formKey.currentContext);
                              return;
                            }
                            form.save();

                            final roomId = selectedRoomId!;
                            final room = _rooms.firstWhere(
                              (r) => r['id'] == roomId,
                            );
                            final roomNumber =
                                room['room_number'] as String? ?? '';
                            final chosen =
                                (_residentsByRoom[roomId] ??
                                        <Map<String, dynamic>>[])
                                    .where(
                                      (r) =>
                                          selectedResidentIds.contains(r['id']),
                                    )
                                    .toList();
                            final fine =
                                double.tryParse(fineController.text.trim()) ??
                                0.0;
                            final nowTs = DateTime.now();
                            final stamp = nowTs
                                .toIso8601String()
                                .substring(0, 16)
                                .replaceAll('T', ' ');

                            final db = sl<DatabaseService>();
                            final messenger = ScaffoldMessenger.of(context);
                            final navigator = Navigator.of(modalCtx);

                            Map<String, dynamic> fieldsFor(
                              Map<String, dynamic> res,
                            ) => {
                              'resident_id': res['id'],
                              'resident_name':
                                  (res['name'] as String?)?.trim().isNotEmpty ==
                                      true
                                  ? res['name']
                                  : 'Resident',
                              'room_number': roomNumber,
                              'category': category,
                              'severity': severity,
                              'fine_amount': fine,
                              'notes': notesController.text.trim(),
                              'action_taken': actionTaken,
                            };

                            if (isEdit) {
                              // Editing keeps the original log time and targets exactly one resident.
                              await db.updateIncident(
                                existing['id'] as String,
                                fieldsFor(chosen.first),
                              );
                            } else {
                              // A fine and a warning belong to one person, so every selected
                              // resident gets their own record in the official diary.
                              for (final res in chosen) {
                                await db.insertIncident({
                                  'id':
                                      'inc_${nowTs.millisecondsSinceEpoch}_${res['id']}',
                                  ...fieldsFor(res),
                                  'timestamp': stamp,
                                });
                              }
                            }

                            final names = chosen
                                .map((r) => r['name'] as String? ?? 'Resident')
                                .join(', ');
                            navigator.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isEdit
                                      ? '✅ Incident updated for $names (Room $roomNumber)'
                                      : '⚠️ Infraction logged to official Security Diary for $names (Room $roomNumber)!',
                                ),
                                backgroundColor: isEdit
                                    ? hgModal.vacant
                                    : hgModal.danger,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            if (mounted) {
                              _loadData();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hgModal.danger,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: Text(
                            isEdit
                                ? 'Update Incident'
                                : 'Save Incident to Official Diary',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<DateTime?> _pickReminderDate(BuildContext ctx, DateTime? current) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final seed = current ?? now.add(const Duration(hours: 1));
    final initial = seed.isBefore(today) ? today : seed;
    return showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
  }

  Future<TimeOfDay?> _pickReminderTime(BuildContext ctx, DateTime? current) {
    return showTimePicker(
      context: ctx,
      initialTime: TimeOfDay.fromDateTime(
        current ?? DateTime.now().add(const Duration(hours: 1)),
      ),
    );
  }

  /// A reminder time must be in the future, unless it is the already-saved
  /// time of a record being edited (so other fields can still be changed).
  String? _validateReminderTime(DateTime? value, DateTime? original) {
    if (value == null) return null;
    if (original != null && original == value) return null;
    if (value.isBefore(DateTime.now())) return 'Pick a time in the future';
    return null;
  }

  /// Create ([existing] == null) or edit a user / facility complaint.
  /// Location is chosen floor -> room -> residents, so one or many residents
  /// of the same room can be attached to the same issue.
  void _openUserLogForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();
    final timeKey = GlobalKey<FormFieldState<DateTime?>>();
    final originalAt = isEdit
        ? UserLogHelpers.parseReminderAt(existing['remainder_at'])
        : null;

    final titleController = TextEditingController(
      text: existing?['title'] as String? ?? '',
    );
    final notesController = TextEditingController(
      text: existing?['notes'] as String? ?? '',
    );

    final categories = <String>[
      'Power & Water',
      'Fan & Geyser',
      'Room Cleaning',
      'Food / Mess',
      'Wi-Fi / Internet',
      'Plumbing',
      'Other',
    ];
    var selectedCategory = existing?['category'] as String? ?? 'Power & Water';
    if (!categories.contains(selectedCategory)) {
      categories.insert(0, selectedCategory);
    }

    const priorities = ['High', 'Medium', 'Low'];
    const statuses = ['Open', 'In Progress', 'Resolved'];
    var selectedPriority = existing?['priority'] as String? ?? 'High';
    if (!priorities.contains(selectedPriority)) selectedPriority = 'Medium';
    var selectedStatus = existing?['status'] as String? ?? 'Open';
    if (!statuses.contains(selectedStatus)) selectedStatus = 'Open';

    // Location (floor -> room). Older records only have free text, so the room is looked up from it.
    int? selectedFloor;
    String? selectedRoomId;
    if (isEdit) {
      final ids = UserLogHelpers.logRoomIds(existing, _rooms);
      if (ids.isNotEmpty) {
        selectedRoomId = ids.first;
        final room = _rooms.firstWhere((r) => r['id'] == selectedRoomId);
        selectedFloor = (room['floor_number'] as num?)?.toInt();
      }
    }
    final originalRoomId = selectedRoomId;
    final originalResidentIds = isEdit
        ? UserLogHelpers.residentIdsOf(existing).toSet()
        : <String>{};
    var selectedResidentIds = <String>{};

    Set<String> initialResidentsFor(String? roomId) {
      if (roomId == null || roomId != originalRoomId) return <String>{};
      final valid = (_residentsByRoom[roomId] ?? const [])
          .map((r) => r['id'] as String)
          .toSet();
      return originalResidentIds.intersection(valid);
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.hg.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final hgModal = modalCtx.hg;
            final floors = UserLogHelpers.floorsOf(_rooms);
            final floorNow = selectedFloor;
            final roomsOnFloor = floorNow == null
                ? <Map<String, dynamic>>[]
                : UserLogHelpers.roomsOnFloor(_rooms, floorNow);
            final roomIdNow = selectedRoomId;
            final roomResidents = roomIdNow == null
                ? <Map<String, dynamic>>[]
                : (_residentsByRoom[roomIdNow] ?? <Map<String, dynamic>>[]);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 12,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    key: const ValueKey('sheetLogUserIssue'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: hgModal.borderStrong,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          HgDuotoneBadge(
                            icon: HgIcons.wrenchDuotone,
                            color: hgModal.brand,
                            background: hgModal.brandSoft,
                            borderColor: hgModal.brand.withValues(alpha: 0.25),
                            size: 38,
                            iconSize: 19,
                            radius: 11,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              isEdit
                                  ? 'Edit User Complaint'
                                  : 'Log User / Facility Complaint',
                              style: AppTheme.display(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                                color: hgModal.ink,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 20, color: hgModal.inkSecondary),
                            onPressed: () => Navigator.pop(modalCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Visual Category Icon Chip Grid
                      Text(
                        'Complaint Category *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: modalCtx.hg.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: categories.map((c) {
                          final isSelected = selectedCategory == c;
                          final hgModal = modalCtx.hg;
                          return InkWell(
                            onTap: () => setModalState(() => selectedCategory = c),
                            borderRadius: BorderRadius.circular(11),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? hgModal.brand
                                    : hgModal.surfaceTonal,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: isSelected
                                      ? hgModal.brand
                                      : hgModal.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PhosphorIcon(
                                    HgIcons.categoryDuotone(c),
                                    size: 14,
                                    color: isSelected
                                        ? hgModal.onBrand
                                        : hgModal.brand,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    c,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? hgModal.onBrand
                                          : hgModal.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      // Title
                      TextFormField(
                        controller: titleController,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        decoration: const InputDecoration(
                          labelText: 'Issue Title *',
                          hintText: 'e.g. Low voltage or Geyser MCB tripped',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Issue title is required'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Location: Floor -> Room -> Residents
                      Text(
                        'Where is the problem? *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hgModal.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_rooms.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'No rooms are configured yet. Add floors and rooms first.',
                            style: TextStyle(
                              fontSize: 12,
                              color: hgModal.danger,
                            ),
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              key: const ValueKey('formFloorDropdown'),
                              initialValue: selectedFloor,
                              isExpanded: true,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              decoration: const InputDecoration(
                                labelText: 'Floor *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: floors
                                  .map(
                                    (f) => DropdownMenuItem(
                                      value: f,
                                      child: Text(
                                        UserLogHelpers.floorLabel(f),
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              validator: (v) =>
                                  v == null ? 'Select a floor' : null,
                              onChanged: (v) => setModalState(() {
                                selectedFloor = v;
                                selectedRoomId = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(
                                'formRoomDropdown_${floorNow ?? 'none'}',
                              ),
                              initialValue: selectedRoomId,
                              isExpanded: true,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              decoration: const InputDecoration(
                                labelText: 'Room *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: roomsOnFloor
                                  .map(
                                    (r) => DropdownMenuItem(
                                      value: r['id'] as String,
                                      child: Text(
                                        'Room ${r['room_number']}',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              validator: (v) =>
                                  v == null ? 'Select a room' : null,
                              onChanged: floorNow == null
                                  ? null
                                  : (v) =>
                                        setModalState(() => selectedRoomId = v),
                            ),
                          ),
                        ],
                      ),
                      if (roomIdNow != null) ...[
                        const SizedBox(height: 10),
                        FormField<Set<String>>(
                          key: ValueKey('formResidents_$roomIdNow'),
                          initialValue: initialResidentsFor(roomIdNow),
                          validator: (v) =>
                              (roomResidents.isNotEmpty &&
                                  (v == null || v.isEmpty))
                              ? 'Select at least one resident'
                              : null,
                          onSaved: (v) => selectedResidentIds = v ?? <String>{},
                          builder: (state) {
                            final selected = state.value ?? <String>{};
                            final allIds = roomResidents
                                .map((r) => r['id'] as String)
                                .toSet();
                            final allSelected =
                                allIds.isNotEmpty &&
                                selected.containsAll(allIds);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Residents facing this issue *',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: hgModal.inkSecondary,
                                        ),
                                      ),
                                    ),
                                    if (roomResidents.length > 1)
                                      TextButton(
                                        key: const ValueKey(
                                          'formSelectAllResidents',
                                        ),
                                        onPressed: () => state.didChange(
                                          allSelected ? <String>{} : allIds,
                                        ),
                                        child: Text(
                                          allSelected
                                              ? 'Clear all'
                                              : 'Select all',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                ),
                                if (roomResidents.isEmpty)
                                  Text(
                                    'No residents are staying in this room right now.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: hgModal.inkMuted,
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: roomResidents.map((r) {
                                      final rid = r['id'] as String;
                                      final isChosen = selected.contains(rid);
                                      return FilterChip(
                                        key: ValueKey('formResident_$rid'),
                                        showCheckmark: false,
                                        label: Text(
                                          r['name'] as String? ?? 'Resident',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isChosen ? hgModal.onBrand : hgModal.ink,
                                            fontWeight: isChosen ? FontWeight.w700 : FontWeight.w500,
                                          ),
                                        ),
                                        selected: isChosen,
                                        selectedColor: hgModal.brand,
                                        backgroundColor: hgModal.surfaceTonal,
                                        side: BorderSide(color: isChosen ? hgModal.brand : hgModal.border),
                                        onSelected: (on) {
                                          final next = <String>{...selected};
                                          on ? next.add(rid) : next.remove(rid);
                                          state.didChange(next);
                                        },
                                      );
                                    }).toList(),
                                  ),
                                if (state.hasError)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 6,
                                      left: 4,
                                    ),
                                    child: Text(
                                      state.errorText!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: hgModal.danger,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 12),

                      // Priority & Status
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedPriority,
                              decoration: const InputDecoration(
                                labelText: 'Priority',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: priorities
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(p),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedPriority = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedStatus,
                              decoration: const InputDecoration(
                                labelText: 'Status',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: statuses
                                  .map(
                                    (s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedStatus = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Notes / Details (also used as part of the reminder message)
                      TextFormField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Detailed Notes',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Reminder: only the date & time are chosen; the reminder text is the issue title + notes.
                      Text(
                        'Reminder date & time (optional)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: hgModal.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'The reminder will use the issue title and notes above.',
                        style: TextStyle(
                          fontSize: 11,
                          color: hgModal.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ReminderDateTimeField(
                        key: timeKey,
                        initialValue: originalAt,
                        validator: (v) => _validateReminderTime(v, originalAt),
                        onPickDate: (current) =>
                            _pickReminderDate(modalCtx, current),
                        onPickTime: (current) =>
                            _pickReminderTime(modalCtx, current),
                      ),
                      const SizedBox(height: 16),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hgModal.brand,
                            foregroundColor: hgModal.onBrand,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: () async {
                            final form = formKey.currentState!;
                            if (!form.validate()) {
                              scrollToFirstFormError(formKey.currentContext);
                              return;
                            }
                            form.save();

                            final roomId = selectedRoomId!;
                            final room = _rooms.firstWhere(
                              (r) => r['id'] == roomId,
                            );
                            final roomNumber =
                                room['room_number'] as String? ?? '';
                            final chosen =
                                (_residentsByRoom[roomId] ??
                                        <Map<String, dynamic>>[])
                                    .where(
                                      (r) =>
                                          selectedResidentIds.contains(r['id']),
                                    )
                                    .toList();
                            final names = chosen
                                .map((r) => r['name'] as String? ?? '')
                                .where((n) => n.isNotEmpty)
                                .join(', ');
                            final title = titleController.text.trim();
                            final at = timeKey.currentState?.value;

                            final data = <String, dynamic>{
                              'category': selectedCategory,
                              'title': title,
                              'floor_number': (room['floor_number'] as num?)
                                  ?.toInt(),
                              'room_id': roomId,
                              'room_number': roomNumber,
                              'resident_ids': UserLogHelpers.joinResidentIds(
                                chosen.map((r) => r['id'] as String),
                              ),
                              'resident_name': names.isNotEmpty
                                  ? names
                                  : 'No resident',
                              'priority': selectedPriority,
                              'status': selectedStatus,
                              'remainder': UserLogHelpers.composeRemainder(
                                title,
                                at,
                              ),
                              'remainder_text': title,
                              'remainder_at': at?.toIso8601String(),
                              'notes': notesController.text.trim(),
                            };

                            final messenger = ScaffoldMessenger.of(context);
                            final navigator = Navigator.of(modalCtx);
                            final db = sl<DatabaseService>();
                            if (isEdit) {
                              // A new reminder time must be notified again.
                              if (originalAt != at) {
                                data['remainder_notified'] = 0;
                              }
                              await db.updateUserLog(
                                existing['id'] as String,
                                data,
                              );
                            } else {
                              data['id'] =
                                  'ulog_${DateTime.now().millisecondsSinceEpoch}';
                              data['created_at'] = DateTime.now()
                                  .toIso8601String();
                              data['remainder_notified'] = 0;
                              await db.insertUserLog(data);
                            }

                            if (at != null && at.isAfter(DateTime.now())) {
                              final notifId = ((isEdit ? existing['id'] : data['id']) as String).hashCode.abs() % 2147483647;
                              await sl<NotificationService>().scheduleReminder(
                                id: notifId,
                                title: 'Reminder: $title',
                                body: 'Room $roomNumber • ${data['resident_name']}',
                                scheduledDate: at,
                                payload: 'user_log:${isEdit ? existing['id'] : data['id']}',
                              );
                            }

                            navigator.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                backgroundColor: hgModal.vacant,
                                content: Text(
                                  isEdit
                                      ? '✅ Complaint updated for Room $roomNumber: $title'
                                      : '✅ Complaint logged for Room $roomNumber: $title!',
                                ),
                              ),
                            );
                            if (mounted) _loadData();
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: Text(
                            isEdit
                                ? 'Update Complaint'
                                : 'Save User Complaint & Set Remainder',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEditRemainderDialog(Map<String, dynamic> log) {
    final formKey = GlobalKey<FormState>();
    final timeKey = GlobalKey<FormFieldState<DateTime?>>();
    final originalAt = UserLogHelpers.parseReminderAt(log['remainder_at']);
    final issueTitle = (log['title'] as String? ?? '').trim();

    showDialog(
      context: context,
      builder: (dlgCtx) {
        final hgDlg = dlgCtx.hg;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Icon(Icons.alarm_on_rounded, color: hgDlg.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Edit Reminder: ${log['room_number']}',
                  style: AppTheme.display(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: hgDlg.ink,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Issue: $issueTitle',
                    style: TextStyle(
                      fontSize: 12,
                      color: hgDlg.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'The reminder will use the issue title and notes.',
                    style: TextStyle(fontSize: 11, color: hgDlg.inkMuted),
                  ),
                  const SizedBox(height: 12),
                  _ReminderDateTimeField(
                    key: timeKey,
                    initialValue: originalAt,
                    validator: (v) => _validateReminderTime(v, originalAt),
                    onPickDate: (current) => _pickReminderDate(dlgCtx, current),
                    onPickTime: (current) => _pickReminderTime(dlgCtx, current),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: hgDlg.brand,
                foregroundColor: hgDlg.onBrand,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(dlgCtx);
                final db = sl<DatabaseService>();
                final at = timeKey.currentState?.value;
                await db.updateUserLog(log['id'] as String, {
                  'remainder': UserLogHelpers.composeRemainder(issueTitle, at),
                  'remainder_text': issueTitle,
                  'remainder_at': at?.toIso8601String(),
                  if (at != originalAt) 'remainder_notified': 0,
                });

                final notifId = (log['id'] as String).hashCode.abs() % 2147483647;
                if (at != null && at.isAfter(DateTime.now())) {
                  await sl<NotificationService>().scheduleReminder(
                    id: notifId,
                    title: 'Reminder: $issueTitle',
                    body: 'Room ${log['room_number']} • ${log['resident_name']}',
                    scheduledDate: at,
                    payload: 'user_log:${log['id']}',
                  );
                } else {
                  await sl<NotificationService>().cancelNotification(notifId);
                }
                navigator.pop();
                messenger.showSnackBar(
                  SnackBar(
                    backgroundColor: hgDlg.brand,
                    content: const Text('Reminder updated!'),
                  ),
                );
                if (mounted) _loadData();
              },
              child: const Text('Save Reminder'),
            ),
          ],
        );
      },
    );
  }

  void _showUserLogWhatsAppDialog(Map<String, dynamic> log) {
    final legacyNote = UserLogHelpers.reminderNote(log);
    final showLegacyNote =
        legacyNote != 'Follow-up pending' &&
        legacyNote != (log['title'] as String? ?? '').trim();
    final message =
        'Hello ${log['resident_name']},\n'
        'Update regarding your complaint for Room ${log['room_number']} (${log['title']}):\n'
        'Status: ${log['status']}\n'
        '${showLegacyNote ? 'Reminder / Action: $legacyNote' : ''}'
        '${UserLogHelpers.parseReminderAt(log['remainder_at']) == null ? '' : '\nReminder time: ${UserLogHelpers.formatReminderTime(UserLogHelpers.parseReminderAt(log['remainder_at'])!)}'}\n\n'
        'Hostel Management is actively handling this issue. Thank you for your patience!';

    final resName = log['resident_name'] as String? ?? '';
    String? phone;
    for (final rList in _residentsByRoom.values) {
      for (final r in rList) {
        if ((r['name'] as String? ?? '').toLowerCase() == resName.toLowerCase()) {
          phone = r['phone'] as String?;
          break;
        }
      }
      if (phone != null) break;
    }

    showHgWhatsAppPreviewSheet(
      context: context,
      title: 'WhatsApp Complaint Update',
      recipientName: '$resName (Room ${log['room_number']})',
      phone: phone,
      message: message,
      sendLabel: 'Send WhatsApp',
      onSendWhatsApp: () async {
        await sl<WhatsAppService>().sendDirect(
          rawPhone: phone,
          message: message,
          context: context,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final isUserTier = _selectedLogTier == 1;
    final topInset = MediaQuery.of(context).padding.top;

    final activeUserLogs = _userLogs
        .where((l) => !RecordArchive.isResolvedStatus(l['status']))
        .toList();
    final resolvedUserCount = _userLogs.length - activeUserLogs.length;
    final openUserCount =
        activeUserLogs.where((l) => l['status'] == 'Open').length;
    final inProgUserCount = activeUserLogs.length - openUserCount;

    final activeIncidents =
        _incidents.where((i) => !IncidentStatus.isResolved(i)).toList();
    final resolvedIncCount = _incidents.length - activeIncidents.length;
    final openIncCount = activeIncidents
        .where((i) => IncidentStatus.of(i) == IncidentStatus.open)
        .length;
    final inProgIncCount = activeIncidents.length - openIncCount;
    final payableIncFines = activeIncidents.fold<double>(
      0,
      (s, i) => s + IncidentHelpers.outstandingFine(i),
    );

    Widget telemetryPill({
      required Color dotColor,
      required String text,
      bool highlightDanger = false,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: highlightDanger
              ? const Color(0xFFE11D48).withValues(alpha: 0.24)
              : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: highlightDanger
                ? const Color(0xFFFB7185).withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.15),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6.5,
              height: 6.5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              text,
              style: AppTheme.display(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: highlightDanger
                    ? const Color(0xFFFFE4E8)
                    : hg.heroInk,
                tabular: true,
              ),
            ),
          ],
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: hg.canvas,
        body: Column(
          children: [
            // Full-Bleed Vibrant Modern Teal Operations Command Vault Header
            HgHeroCard(
              fullBleedTop: true,
              borderRadius: 26,
              padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Incident Diary',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: hg.heroInk,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: isUserTier
                            ? const Color(0xFFFFFFFF)
                            : const Color(0xFFE11D48),
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          onTap: isUserTier
                              ? () => _openUserLogForm()
                              : () => _openLogIncidentModal(),
                          borderRadius: BorderRadius.circular(999),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7.5,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: isUserTier
                                      ? const Color(0xFF0F766E)
                                      : Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isUserTier ? 'Report' : 'Log',
                                  style: AppTheme.display(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: isUserTier
                                        ? const Color(0xFF0F766E)
                                        : Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_refreshing)
                        Container(
                          key: const ValueKey('incidentsRefreshing'),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: hg.heroAccent,
                            ),
                          ),
                        )
                      else
                        Material(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: CircleBorder(
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: InkWell(
                            onTap: _loadData,
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 34,
                              height: 34,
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
                  const SizedBox(height: 11),

                  // Operations Telemetry + Interactive Live Resolution Cockpit Donut
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUserTier
                                  ? 'Hostel Maintenance & Requests'
                                  : 'House Rules & Discipline Register',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: hg.heroInkMuted,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: isUserTier
                                  ? [
                                      telemetryPill(
                                        dotColor: activeUserLogs.isEmpty
                                            ? const Color(0xFF34D399)
                                            : hg.heroAccent,
                                        text: '${activeUserLogs.length} Active',
                                      ),
                                      telemetryPill(
                                        dotColor: openUserCount > 0
                                            ? const Color(0xFFFB7185)
                                            : const Color(0xFF34D399),
                                        text: '$openUserCount Open',
                                      ),
                                      telemetryPill(
                                        dotColor: const Color(0xFFFBBF24),
                                        text: '$inProgUserCount In Progress',
                                      ),
                                    ]
                                  : [
                                      telemetryPill(
                                        dotColor: activeIncidents.isEmpty
                                            ? const Color(0xFF34D399)
                                            : const Color(0xFFFB7185),
                                        text: '${activeIncidents.length} Active',
                                      ),
                                      telemetryPill(
                                        dotColor: const Color(0xFFFBBF24),
                                        text:
                                            '$openIncCount Open · $inProgIncCount Prog',
                                      ),
                                      if (payableIncFines > 0)
                                        telemetryPill(
                                          dotColor: const Color(0xFFFB7185),
                                          text:
                                              'Fines ₹${payableIncFines.toInt()}',
                                          highlightDanger: true,
                                        ),
                                    ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      HgCollectionDonutGauge(
                        paidCount: isUserTier
                            ? resolvedUserCount
                            : resolvedIncCount,
                        totalCount: isUserTier
                            ? _userLogs.length
                            : _incidents.length,
                        size: 68,
                        subLabel: 'DONE',
                        onTap: () => setState(() {
                          if (isUserTier) {
                            _userLogShowResolved = !_userLogShowResolved;
                          } else {
                            _incidentShowResolved = !_incidentShowResolved;
                          }
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Integrated Frosted Glass 2-Tier Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            key: const ValueKey('tabBtnUserLogs'),
                            onTap: () => setState(() => _selectedLogTier = 1),
                            borderRadius: BorderRadius.circular(11),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8.5,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedLogTier == 1
                                    ? const Color(0xFFFFFFFF)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  PhosphorIcon(
                                    HgIcons.wrenchDuotone,
                                    size: 15.5,
                                    color: _selectedLogTier == 1
                                        ? const Color(0xFF0D9488)
                                        : hg.heroInkMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'User Logs (${_userLogs.length})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.display(
                                        fontSize: 12.5,
                                        fontWeight: _selectedLogTier == 1
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: _selectedLogTier == 1
                                            ? const Color(0xFF0F514A)
                                            : hg.heroInkMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: InkWell(
                            key: const ValueKey('tabBtnIncidentLogs'),
                            onTap: () => setState(() => _selectedLogTier = 0),
                            borderRadius: BorderRadius.circular(11),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 8.5,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedLogTier == 0
                                    ? const Color(0xFFE11D48)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  PhosphorIcon(
                                    HgIcons.shieldWarningDuotone,
                                    size: 15.5,
                                    color: _selectedLogTier == 0
                                        ? Colors.white
                                        : hg.heroInkMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Incident Logs (${_incidents.length})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.display(
                                        fontSize: 12.5,
                                        fontWeight: _selectedLogTier == 0
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: _selectedLogTier == 0
                                            ? Colors.white
                                            : hg.heroInkMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Main Content View based on Tier
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(color: hg.brand),
                    )
                  : _selectedLogTier == 0
                      ? _buildIncidentLogsView()
                      : _buildUserLogsView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncidentLogsView() {
    final active = _incidents.where((i) => !IncidentStatus.isResolved(i)).toList();
    final resolved = _incidents.where(IncidentStatus.isResolved).toList();
    return SingleChildScrollView(
      key: const ValueKey('containerIncidentLogsView'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionToggle(
            activeKey: 'incidentStatusChip_Active',
            resolvedKey: 'incidentStatusChip_Resolved',
            activeCount: active.length,
            resolvedCount: resolved.length,
            showResolved: _incidentShowResolved,
            accent: const Color(0xFFE11D48),
            onChanged: (v) => setState(() => _incidentShowResolved = v),
          ),
          const SizedBox(height: 10),

          if (!_incidentShowResolved)
            ..._buildActiveIncidents(active, resolved.length)
          else
            ..._buildResolvedIncidents(resolved),
        ],
      ),
    );
  }

  static const _activeAll = 'all';

  String? _incidentOpenedMonth(Map<String, dynamic> inc) =>
      RecordArchive.openedMonth(inc, 'timestamp');

  String? _incidentClosedMonth(Map<String, dynamic> inc) =>
      RecordArchive.closedMonth(inc, 'timestamp');

  /// Active list: every unresolved incident, whatever month it was logged in,
  /// grouped under month headers (newest first).
  List<Widget> _buildActiveIncidents(List<Map<String, dynamic>> active, int resolvedCount) {
    final hg = context.hg;
    final openN = active.where((i) => IncidentStatus.of(i) == IncidentStatus.open).length;
    final progN = active.length - openN;
    final shown = _incidentActiveFilter == _activeAll
        ? active
        : active.where((i) => IncidentStatus.of(i) == _incidentActiveFilter).toList();
    final payable = active.fold<double>(0, (s, i) => s + IncidentHelpers.outstandingFine(i));

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            _incidentFilterChip('incidentActiveFilter_all', 'All active (${active.length})', _activeAll),
            const SizedBox(width: 6),
            _incidentFilterChip('incidentStatusChip_Open', 'Open ($openN)', IncidentStatus.open),
            const SizedBox(width: 6),
            _incidentFilterChip('incidentStatusChip_In Progress', 'In Progress ($progN)', IncidentStatus.inProgress),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: hg.isDark
              ? const Color(0xFF0E1B1F)
              : const Color(0xFFEDF6F5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hg.isDark
                ? Colors.white.withValues(alpha: 0.06)
                : const Color(0xFFDCEAE7),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${active.length} active • $openN open • $progN in progress',
                key: const ValueKey('incidentSummary'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: hg.inkSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
              decoration: BoxDecoration(
                color: payable > 0
                    ? hg.danger.withValues(alpha: hg.isDark ? 0.20 : 0.12)
                    : hg.surface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Fines payable ₹${payable.toInt()}',
                key: const ValueKey('incidentFinesSummary'),
                style: AppTheme.display(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: payable > 0 ? hg.danger : hg.inkMuted,
                  tabular: true,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (_incidents.isEmpty)
        _buildCleanRecordCard()
      else if (shown.isEmpty)
        _buildEmptyFilterCard(
          key: 'incidentEmptyFilter',
          title: _incidentActiveFilter == _activeAll
              ? 'No active incidents — all clear'
              : 'No $_incidentActiveFilter incidents right now',
          subtitle: resolvedCount > 0
              ? '$resolvedCount resolved ${resolvedCount == 1 ? 'record is' : 'records are'} kept under Resolved.'
              : 'Nothing needs your attention.',
        )
      else
        for (final group in RecordArchive.groupByMonth(shown, _incidentOpenedMonth)) ...[
          _buildMonthHeader('incidentMonthHeader_${group.key}', group.key, group.value.length, 'active'),
          ...group.value.map(_buildIncidentCard),
        ],
    ];
  }

  /// Resolved archive, browsed one month at a time (month the incident was closed).
  List<Widget> _buildResolvedIncidents(List<Map<String, dynamic>> resolved) {
    final hg = context.hg;
    final months = RecordArchive.monthKeys(resolved, _incidentClosedMonth, includeCurrent: true);
    var selected = _incidentArchiveMonth ?? RecordArchive.defaultArchiveMonth(resolved, _incidentClosedMonth);
    if (selected != RecordArchive.allMonths && !months.contains(selected)) {
      selected = RecordArchive.defaultArchiveMonth(resolved, _incidentClosedMonth);
    }
    final sorted = [...resolved]
      ..sort((a, b) => ((b['resolved_at'] ?? b['timestamp']) as String? ?? '')
          .compareTo((a['resolved_at'] ?? a['timestamp']) as String? ?? ''));
    final inView = selected == RecordArchive.allMonths
        ? sorted
        : sorted.where((i) => _incidentClosedMonth(i) == selected).toList();
    final waived = inView.fold<double>(0, (s, i) => s + IncidentHelpers.recordedFine(i));
    final title = selected == RecordArchive.allMonths ? 'All months' : IncidentHelpers.monthLabel(selected);

    return [
      _buildMonthChips(
        keyPrefix: 'incidentMonthChip_',
        months: months,
        selected: selected,
        countOf: (k) => resolved.where((i) => _incidentClosedMonth(i) == k).length,
        onSelected: (k) => setState(() => _incidentArchiveMonth = k),
        accent: hg.vacant,
      ),
      const SizedBox(height: 10),
      _buildArchiveTitle(
        title: title,
        titleKey: 'incidentArchiveTitle',
        summaryKey: 'incidentArchiveSummary',
        summary: '${inView.length} resolved${waived > 0 ? ' • Fines waived ₹${waived.toInt()}' : ''}',
      ),
      const SizedBox(height: 10),
      if (inView.isEmpty)
        _buildEmptyFilterCard(
          key: 'incidentEmptyFilter',
          title: 'No resolved incidents in $title',
          subtitle: 'Incidents you resolve are archived here by the month they were closed.',
        )
      else if (selected == RecordArchive.allMonths)
        for (final group in RecordArchive.groupByMonth(inView, _incidentClosedMonth)) ...[
          _buildMonthHeader('incidentMonthHeader_${group.key}', group.key, group.value.length, 'resolved'),
          ...group.value.map(_buildIncidentCard),
        ]
      else
        ...inView.map(_buildIncidentCard),
    ];
  }

  Widget _incidentFilterChip(String key, String label, String value) {
    final hg = context.hg;
    final selected = _incidentActiveFilter == value;
    const crimson = Color(0xFFE11D48);
    return ChoiceChip(
      key: ValueKey(key),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      shape: const StadiumBorder(),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? Colors.white : hg.ink,
        ),
      ),
      selected: selected,
      selectedColor: crimson,
      backgroundColor: hg.surface,
      side: BorderSide(color: selected ? crimson : hg.border),
      onSelected: (_) => setState(() => _incidentActiveFilter = value),
    );
  }

  // ------------------------------------------------- shared archive widgets

  /// Compact inline switch between the working list and the Resolved archive,
  /// optionally paired with a right-aligned status summary pill to avoid double chrome rows.
  Widget _buildSectionToggle({
    required String activeKey,
    required String resolvedKey,
    required int activeCount,
    required int resolvedCount,
    required bool showResolved,
    required Color accent,
    required ValueChanged<bool> onChanged,
    String? trailingSummary,
  }) {
    final hg = context.hg;
    Widget pill(String key, IconData icon, String label, bool selected, Color color, VoidCallback onTap) {
      final onColor = color.computeLuminance() > 0.34 ? const Color(0xFF06211F) : Colors.white;
      return InkWell(
        key: ValueKey(key),
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
          decoration: BoxDecoration(
            color: selected ? color : hg.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? color : hg.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: selected ? onColor : hg.inkMuted),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? onColor : hg.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              pill(activeKey, Icons.pending_actions_rounded, 'Active ($activeCount)', !showResolved, accent,
                  () => onChanged(false)),
              pill(resolvedKey, Icons.task_alt_rounded, 'Resolved ($resolvedCount)', showResolved,
                  hg.vacant, () => onChanged(true)),
            ],
          ),
          if (trailingSummary != null)
            Text(
              trailingSummary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: hg.inkMuted,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMonthChips({
    required String keyPrefix,
    required List<String> months,
    required String selected,
    required int Function(String) countOf,
    required ValueChanged<String> onSelected,
    required Color accent,
  }) {
    final hg = context.hg;
    Widget chip(String value, String label) {
      final isSel = selected == value;
      final onAccent = accent.computeLuminance() > 0.34 ? const Color(0xFF06211F) : Colors.white;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          key: ValueKey('$keyPrefix$value'),
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          labelPadding: const EdgeInsets.symmetric(horizontal: 2),
          shape: const StadiumBorder(),
          label: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
              color: isSel ? onAccent : hg.ink,
            ),
          ),
          selected: isSel,
          selectedColor: accent,
          backgroundColor: hg.surface,
          side: BorderSide(color: isSel ? accent : hg.border),
          onSelected: (_) => onSelected(value),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final k in months) chip(k, '${IncidentHelpers.monthShortLabel(k)} (${countOf(k)})'),
          chip(RecordArchive.allMonths, 'All months'),
        ],
      ),
    );
  }

  Widget _buildArchiveTitle({
    required String title,
    required String titleKey,
    required String summaryKey,
    required String summary,
  }) {
    final hg = context.hg;
    return Row(
      children: [
        Icon(Icons.calendar_month_rounded, size: 16, color: hg.vacant),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            key: ValueKey(titleKey),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: hg.ink),
          ),
        ),
        Text(
          summary,
          key: ValueKey(summaryKey),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: hg.inkMuted),
        ),
      ],
    );
  }

  Widget _buildMonthHeader(String key, String monthKey, int count, String noun) {
    final hg = context.hg;
    return Padding(
      key: ValueKey(key),
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        children: [
          Text(
            RecordArchive.monthTitle(monthKey),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: hg.inkSecondary),
          ),
          const SizedBox(width: 8),
          Text('$count $noun', style: TextStyle(fontSize: 11, color: hg.inkMuted)),
          const SizedBox(width: 8),
          Expanded(child: Divider(height: 1, color: hg.border)),
        ],
      ),
    );
  }

  Widget _buildEmptyFilterCard({required String key, required String title, required String subtitle}) {
    final hg = context.hg;
    return HgSurfaceCard(
      key: ValueKey(key),
      padding: const EdgeInsets.all(24),
      borderRadius: 16,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            HgDuotoneBadge(
              icon: HgIcons.checkCircleDuotone,
              color: hg.vacant,
              background: hg.vacantSoft,
              borderColor: hg.vacantBorder,
              size: 46,
              iconSize: 24,
              radius: 14,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.display(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: hg.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: hg.inkMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCleanRecordCard() {
    final hg = context.hg;
    return HgSurfaceCard(
      padding: const EdgeInsets.all(24),
      borderRadius: 16,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            HgDuotoneBadge(
              icon: HgIcons.shieldCheckDuotone,
              color: hg.vacant,
              background: hg.vacantSoft,
              borderColor: hg.vacantBorder,
              size: 48,
              iconSize: 24,
              radius: 14,
            ),
            const SizedBox(height: 10),
            Text(
              'Clean Record: Zero Infractions Logged',
              textAlign: TextAlign.center,
              style: AppTheme.display(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: hg.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'All residents adhering to hostel terms and conditions.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: hg.inkMuted),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------ incident status

  Future<void> _changeIncidentStatus(Map<String, dynamic> inc, String status, String message) async {
    final messenger = ScaffoldMessenger.of(context);
    final hg = context.hg;
    try {
      await sl<DatabaseService>().setIncidentStatus(inc['id'] as String, status);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not update the incident: $e'), backgroundColor: hg.danger),
      );
      return;
    }
    await _loadData();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: status == IncidentStatus.resolved ? hg.vacant : hg.brand,
      ),
    );
  }

  Future<void> _confirmResolveIncident(Map<String, dynamic> inc) async {
    final fine = IncidentHelpers.recordedFine(inc);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final hgDlg = ctx.hg;
        return AlertDialog(
          key: const ValueKey('resolveIncidentDialog'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Resolve Incident?'),
          content: Text(
            fine > 0
                ? '₹${fine.toInt()} fine will be waived and the incident closed. '
                    'It moves to Resolved and you can reopen it later.'
                : 'This incident will be closed. You can reopen it later.',
          ),
          actions: [
            TextButton(
              key: const ValueKey('cancelResolveIncident'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const ValueKey('confirmResolveIncident'),
              style: ElevatedButton.styleFrom(
                backgroundColor: hgDlg.vacant,
                foregroundColor: hgDlg.vacant.computeLuminance() > 0.45
                    ? const Color(0xFF06211F)
                    : Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Resolve'),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    await _changeIncidentStatus(
      inc,
      IncidentStatus.resolved,
      fine > 0
          ? 'Incident resolved — ₹${fine.toInt()} fine waived. Moved to Resolved.'
          : 'Incident resolved. Moved to Resolved.',
    );
  }

  /// Room id an incident belongs to: the resident's current room when they are
  /// still on the roster, otherwise the room matched from the saved room number.
  String? _incidentRoomId(Map<String, dynamic> inc) {
    final rid = inc['resident_id'] as String?;
    if (rid != null && rid.isNotEmpty) {
      for (final e in _residentsByRoom.entries) {
        if (e.value.any((r) => r['id'] == rid)) return e.key;
      }
    }
    final ids = UserLogHelpers.logRoomIds({
      'room_number': inc['room_number'],
    }, _rooms);
    return ids.isEmpty ? null : ids.first;
  }

  /// Flagship border-free Hostel Case Card (zero one-sided colored stripes):
  /// Top borderless status pills + Edit/Delete pinned above title, illustrated
  /// Mini-Room Ops Emblem (`HgRoomOpsBadge`) + Boutique Split-Flap KPI Badge,
  /// recessed Bento Case Dossier stage with embossed seal when closed, and
  /// tactile `HgSlideToCollect` Resolve capsule + glossy amber Start Progress.
  Widget _buildIncidentCard(Map<String, dynamic> inc) {
    final hg = context.hg;
    final id = inc['id'] as String;
    final name = inc['resident_name'] as String? ?? 'Resident';
    final room = inc['room_number'] as String? ?? '';
    final category = inc['category'] as String? ?? 'Infraction';
    final severity = inc['severity'] as String? ?? 'Medium';
    final fine = (inc['fine_amount'] as num?)?.toDouble() ?? 0.0;
    final action = inc['action_taken'] as String? ?? 'Warning';
    final timestamp = inc['timestamp'] as String? ?? '';
    final notes = inc['notes'] as String? ?? '';
    final status = IncidentStatus.of(inc);
    final isResolved = status == IncidentStatus.resolved;
    final resolvedAt = inc['resolved_at'] as String? ?? '';
    final finePayable = fine > 0 && !isResolved;
    final statusColor = isResolved
        ? hg.vacant
        : status == IncidentStatus.inProgress
            ? hg.warning
            : hg.danger;

    final roomId = _incidentRoomId(inc);
    int? floorNum;
    if (roomId != null) {
      for (final r in _rooms) {
        if (r['id'] == roomId) floorNum = (r['floor_number'] as num?)?.toInt();
      }
    }
    final floorText = floorNum == null
        ? ''
        : '${UserLogHelpers.floorLabel(floorNum)} • ';

    Color severityColor = hg.warning;
    String sevShort = 'MED';
    final sevLower = severity.toLowerCase();
    if (sevLower == 'high' || sevLower == 'critical') {
      severityColor = hg.danger;
      sevShort = sevLower == 'critical' ? 'CRIT' : 'HIGH';
    } else if (sevLower == 'low') {
      severityColor = hg.vacant;
      sevShort = 'LOW';
    }
    final severityLabel = severity.isEmpty
        ? 'Medium'
        : severity[0].toUpperCase() + severity.substring(1).toLowerCase();

    final Color opsAccent = isResolved
        ? hg.vacant
        : finePayable
            ? hg.danger
            : severityColor;
    final Color opsTileBg = isResolved
        ? (hg.isDark ? const Color(0xFF0C241D) : const Color(0xFFECFDF5))
        : (finePayable || sevLower == 'high' || sevLower == 'critical')
            ? (hg.isDark ? const Color(0xFF211218) : const Color(0xFFFFF5F7))
            : sevLower == 'low'
                ? (hg.isDark ? const Color(0xFF0C241D) : const Color(0xFFECFDF5))
                : (hg.isDark ? const Color(0xFF241B0E) : const Color(0xFFFFFBEB));
    final List<Color> opsPlaque = isResolved
        ? const [Color(0xFF059669), Color(0xFF10B981)]
        : (finePayable || sevLower == 'high' || sevLower == 'critical')
            ? const [Color(0xFFBE123C), Color(0xFFE11D48)]
            : sevLower == 'low'
                ? const [Color(0xFF0B6E66), Color(0xFF0FA396)]
                : const [Color(0xFFB45309), Color(0xFFD97706)];

    final Color flapFg = isResolved
        ? hg.vacant
        : finePayable
            ? hg.danger
            : severityColor;
    final Color flapTop = isResolved
        ? (hg.isDark ? const Color(0xFF0A291F) : const Color(0xFFDCFCE7))
        : (finePayable || sevLower == 'high' || sevLower == 'critical')
            ? (hg.isDark ? const Color(0xFF291319) : const Color(0xFFFFE4E6))
            : sevLower == 'low'
                ? (hg.isDark ? const Color(0xFF0A291F) : const Color(0xFFDCFCE7))
                : (hg.isDark ? const Color(0xFF291E0F) : const Color(0xFFFEF3C7));
    final Color flapBottom = isResolved
        ? (hg.isDark ? const Color(0xFF082119) : const Color(0xFFECFDF5))
        : (finePayable || sevLower == 'high' || sevLower == 'critical')
            ? (hg.isDark ? const Color(0xFF221015) : const Color(0xFFFFF1F2))
            : sevLower == 'low'
                ? (hg.isDark ? const Color(0xFF082119) : const Color(0xFFECFDF5))
                : (hg.isDark ? const Color(0xFF21180B) : const Color(0xFFFFFBEB));

    final Color bentoBg = hg.isDark
        ? const Color(0xFF0A1417)
        : (isResolved ? const Color(0xFFF2FBF7) : const Color(0xFFF3F9F8));
    final Color bentoBorder = hg.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : (isResolved
            ? const Color(0xFFD1FAE5)
            : finePayable
                ? const Color(0xFFFCE0E6)
                : const Color(0xFFE2ECEA));

    return Container(
      key: ValueKey('incidentCard_$id'),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: hg.isDark ? null : hg.surface,
        gradient: hg.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF112024), Color(0xFF0D191D)],
              )
            : null,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hg.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2ECEA),
          width: 1,
        ),
        boxShadow: hg.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x110B4F4A),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: Offset(0, 10),
                ),
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Borderless Status + Severity + Fine Badges (left) & Ghost Edit/Delete pinned top-right above title
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildSoftBadge(
                        key: ValueKey('incidentStatusBadge_$id'),
                        label: isResolved ? 'Resolved • Closed' : status,
                        color: statusColor,
                        showDot: true,
                      ),
                      _buildSoftBadge(
                        label: '$severityLabel Severity',
                        color: severityColor,
                      ),
                      if (fine > 0 && isResolved)
                        _buildSoftBadge(
                          key: const ValueKey('incidentFineWaivedBadge'),
                          label: 'Fine waived (₹${fine.toInt()})',
                          color: hg.inkMuted,
                          neutralBg: hg.surfaceTonal,
                        ),
                      if (finePayable)
                        _buildSoftBadge(
                          key: const ValueKey('incidentFineBadge'),
                          label: 'Fine: ₹${fine.toInt()}',
                          color: hg.danger,
                          tabular: true,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('editIncident_$id'),
                      tooltip: 'Edit incident',
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16.5,
                        color: hg.brand,
                      ),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () => _openLogIncidentModal(existing: inc),
                    ),
                    IconButton(
                      key: ValueKey('deleteIncident_$id'),
                      tooltip: 'Delete incident',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 16.5,
                        color: hg.inkMuted,
                      ),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            title: const Text('Delete Incident Log?'),
                            content: const Text(
                              'Are you sure you want to permanently delete this incident record? This action cannot be undone.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ctx.hg.danger,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );

                        if (confirm == true) {
                          final db = sl<DatabaseService>();
                          await db.deleteIncident(id);
                          _loadData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Incident record deleted'),
                                backgroundColor: context.hg.danger,
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 11),

            // Row 2: Mini-Room Ops Emblem + Category Title / Location + Boutique Split-Flap Counter
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                HgRoomOpsBadge(
                  icon: fine > 0
                      ? HgIcons.gavelDuotone
                      : HgIcons.shieldWarningDuotone,
                  roomCode: _compactRoomPlaque(room),
                  accent: opsAccent,
                  tileBackground: opsTileBg,
                  plaqueColors: opsPlaque,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category,
                        style: AppTheme.display(
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                          color: hg.ink,
                          height: 1.18,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: hg.brand,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              room.isEmpty
                                  ? floorText.replaceAll(' • ', '')
                                  : '${floorText}Room $room',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: hg.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2.5),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 13,
                            color: hg.inkMuted,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: hg.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                HgSplitFlapBadge(
                  mainText: isResolved
                      ? '✓'
                      : finePayable
                          ? '₹${fine.toInt()}'
                          : sevShort,
                  subText: isResolved
                      ? 'CLOSED'
                      : finePayable
                          ? 'PENALTY'
                          : 'SEV',
                  foreground: flapFg,
                  topFlapColor: flapTop,
                  bottomFlapColor: flapBottom,
                  borderColor: flapFg.withValues(alpha: hg.isDark ? 0.34 : 0.24),
                  mainFontSize: isResolved
                      ? 20
                      : finePayable
                          ? (fine >= 10000 ? 12 : 14.5)
                          : 13.5,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Row 3: Recessed Bento Case Dossier Stage (with subtle embossed seal when resolved)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bentoBorder, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                painter: isResolved
                    ? HgPaidSealPainter(
                        color: hg.vacant.withValues(
                          alpha: hg.isDark ? 0.14 : 0.11,
                        ),
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (notes.isNotEmpty) ...[
                        Text(
                          notes,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.38,
                            color: hg.ink,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(
                            height: 1,
                            color: hg.border.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                      Row(
                        children: [
                          Icon(
                            Icons.gavel_rounded,
                            size: 14.5,
                            color: finePayable
                                ? hg.danger
                                : isResolved
                                    ? hg.vacant
                                    : hg.inkSecondary,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              fine <= 0
                                  ? 'Action: $action'
                                  : isResolved
                                      ? 'Action: $action • Fine waived (resolved)'
                                      : 'Action: $action • ₹${fine.toInt()} Fine',
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: finePayable
                                    ? hg.danger
                                    : isResolved
                                        ? hg.vacant
                                        : hg.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (timestamp.isNotEmpty) ...[
                        const SizedBox(height: 4.5),
                        Row(
                          children: [
                            Icon(
                              HgIcons.clock,
                              size: 13,
                              color: hg.inkMuted,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Logged ${AppDate.display(timestamp)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: hg.inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (isResolved && resolvedAt.isNotEmpty) ...[
                        const SizedBox(height: 4.5),
                        Row(
                          key: ValueKey('incidentClosedAt_$id'),
                          children: [
                            Icon(
                              Icons.task_alt_rounded,
                              size: 13.5,
                              color: hg.vacant,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Closed ${AppDate.display(resolvedAt)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: hg.vacant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Row 4: Interactive Tactile Action Row (Slide-or-Tap Resolve + Glossy Start Progress / Reopen)
            Row(
              children: [
                if (status == IncidentStatus.open) ...[
                  _buildGlossyActionOrb(
                    key: ValueKey('progressIncident_$id'),
                    icon: Icons.play_circle_outline_rounded,
                    label: 'Start Progress',
                    width: 108,
                    foreground: hg.warning,
                    gradientColors: hg.isDark
                        ? const [Color(0xFF2C200E), Color(0xFF21180A)]
                        : const [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                    borderColor: hg.warning.withValues(
                      alpha: hg.isDark ? 0.36 : 0.28,
                    ),
                    onTap: () => _changeIncidentStatus(
                      inc,
                      IncidentStatus.inProgress,
                      'Incident marked In Progress.',
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!isResolved)
                  Expanded(
                    child: HgSlideToCollect(
                      buttonKey: ValueKey('resolveIncident_$id'),
                      label: 'Resolve',
                      icon: Icons.check_circle_outline_rounded,
                      height: 44,
                      lightGradient: const [
                        Color(0xFF059669),
                        Color(0xFF10B981),
                      ],
                      darkGradient: const [
                        Color(0xFF10B981),
                        Color(0xFF34D399),
                      ],
                      onCollect: () => _confirmResolveIncident(inc),
                    ),
                  ),
                if (isResolved)
                  Expanded(
                    child: _buildSculptedReopenCapsule(
                      key: ValueKey('reopenIncident_$id'),
                      onTap: () => _changeIncidentStatus(
                        inc,
                        IncidentStatus.open,
                        fine > 0
                            ? 'Incident reopened — ₹${fine.toInt()} fine applies again. Moved to Active.'
                            : 'Incident reopened. Moved to Active.',
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool get _hasLocationFilter =>
      _filterFloor != null ||
      _filterRoomId != null ||
      _filterResidentId != null;

  void _selectFloor(int? floor) {
    setState(() {
      _filterFloor = floor;
      _filterRoomId = null;
      _filterResidentId = null;
    });
  }

  void _selectRoom(String? roomId) {
    setState(() {
      _filterRoomId = roomId;
      _filterResidentId = null;
    });
  }

  void _toggleResident(String residentId) {
    setState(
      () => _filterResidentId = _filterResidentId == residentId
          ? null
          : residentId,
    );
  }

  void _clearLocationFilter() {
    setState(() {
      _filterFloor = null;
      _filterRoomId = null;
      _filterResidentId = null;
    });
  }

  Map<String, dynamic>? _roomById(String? id) {
    if (id == null) return null;
    for (final r in _rooms) {
      if (r['id'] == id) return r;
    }
    return null;
  }

  Map<String, dynamic>? _selectedResident() {
    if (_filterRoomId == null || _filterResidentId == null) return null;
    for (final r
        in _residentsByRoom[_filterRoomId] ?? const <Map<String, dynamic>>[]) {
      if (r['id'] == _filterResidentId) return r;
    }
    return null;
  }

  bool _logInLocationScope(Map<String, dynamic> log) {
    return UserLogHelpers.matchesScope(
      log,
      _rooms,
      floor: _filterFloor,
      roomId: _filterRoomId,
      residentId: _filterResidentId,
      residentName: _selectedResident()?['name'] as String?,
    );
  }

  bool _logMatchesCategory(Map<String, dynamic> l) {
    final cat = (l['category'] as String? ?? '').toLowerCase();
    switch (_userLogFilter) {
      case 'power_water':
        return cat.contains('power') || cat.contains('water');
      case 'fan_geyser':
        final title = (l['title'] as String? ?? '').toLowerCase();
        return cat.contains('fan') ||
            cat.contains('geyser') ||
            title.contains('fan') ||
            title.contains('geyser');
      case 'cleaning':
        return cat.contains('clean') || cat.contains('housekeeping');
      case 'food':
        return cat.contains('food') || cat.contains('mess');
      case 'wifi':
        return cat.contains('wi-fi') || cat.contains('wifi') || cat.contains('internet');
      case 'plumbing':
        return cat.contains('plumb');
      case 'other':
        return cat.contains('other') || cat.contains('carpent') || cat.contains('general');
      default:
        return true;
    }
  }

  String _locationScopeSummary() {
    final parts = <String>[];
    final room = _roomById(_filterRoomId);
    if (_filterFloor != null) {
      parts.add(UserLogHelpers.floorLabel(_filterFloor!));
    }
    if (room != null) parts.add('Room ${room['room_number']}');
    final resident = _selectedResident();
    if (resident != null) parts.add(resident['name'] as String? ?? 'Resident');
    return parts.join(' › ');
  }

  String? _userLogOpenedMonth(Map<String, dynamic> l) => RecordArchive.openedMonth(l, 'created_at');

  String? _userLogClosedMonth(Map<String, dynamic> l) => RecordArchive.closedMonth(l, 'created_at');

  Widget _buildUserLogsView() {
    final scoped = _userLogs.where(_logInLocationScope).toList();
    final activeScoped = scoped.where((l) => !RecordArchive.isResolvedStatus(l['status'])).toList();
    final resolvedScoped = scoped.where((l) => RecordArchive.isResolvedStatus(l['status'])).toList();

    final openCount = scoped.where((l) => l['status'] == 'Open').length;
    final inProgressCount = scoped
        .where((l) => l['status'] == 'In Progress')
        .length;

    // Resolved archive month (month the complaint was closed).
    final archiveMonths = RecordArchive.monthKeys(resolvedScoped, _userLogClosedMonth, includeCurrent: true);
    var archiveMonth = _userLogArchiveMonth ??
        RecordArchive.defaultArchiveMonth(resolvedScoped, _userLogClosedMonth);
    if (archiveMonth != RecordArchive.allMonths && !archiveMonths.contains(archiveMonth)) {
      archiveMonth = RecordArchive.defaultArchiveMonth(resolvedScoped, _userLogClosedMonth);
    }
    final archiveTitle = archiveMonth == RecordArchive.allMonths
        ? 'All months'
        : IncidentHelpers.monthLabel(archiveMonth);
    final resolvedInView = archiveMonth == RecordArchive.allMonths
        ? resolvedScoped
        : resolvedScoped.where((l) => _userLogClosedMonth(l) == archiveMonth).toList();

    final sectionRows = _userLogShowResolved ? resolvedInView : activeScoped;
    final filtered = sectionRows.where(_logMatchesCategory).toList();
    if (_userLogShowResolved) {
      filtered.sort((a, b) => ((b['resolved_at'] ?? b['created_at']) as String? ?? '')
          .compareTo((a['resolved_at'] ?? a['created_at']) as String? ?? ''));
    }
    final groups = RecordArchive.groupByMonth(
      filtered,
      _userLogShowResolved ? _userLogClosedMonth : _userLogOpenedMonth,
    );
    final showGroups = !_userLogShowResolved || archiveMonth == RecordArchive.allMonths;

    return SingleChildScrollView(
      key: const ValueKey('containerUserLogsView'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unified inline Active/Resolved pills + live status count
          _buildSectionToggle(
            activeKey: 'userLogSection_active',
            resolvedKey: 'userLogSection_resolved',
            activeCount: activeScoped.length,
            resolvedCount: resolvedScoped.length,
            showResolved: _userLogShowResolved,
            accent: context.hg.brand,
            trailingSummary: '$openCount open · $inProgressCount in prog',
            onChanged: (v) => setState(() => _userLogShowResolved = v),
          ),
          const SizedBox(height: 10),

          // Location filter: Floor -> Room -> Residents
          _buildLocationFilter(scoped.length),
          const SizedBox(height: 8),

          if (_userLogShowResolved) ...[
            _buildMonthChips(
              keyPrefix: 'userLogMonthChip_',
              months: archiveMonths,
              selected: archiveMonth,
              countOf: (k) => resolvedScoped.where((l) => _userLogClosedMonth(l) == k).length,
              onSelected: (k) => setState(() => _userLogArchiveMonth = k),
              accent: context.hg.vacant,
            ),
            const SizedBox(height: 8),
            _buildArchiveTitle(
              title: archiveTitle,
              titleKey: 'userLogArchiveTitle',
              summaryKey: 'userLogArchiveSummary',
              summary: '${resolvedInView.length} resolved',
            ),
            const SizedBox(height: 8),
          ],

          // Category chips (All 7 categories, zero wasted vertical tap padding)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                _buildFilterChip('all', 'All (${sectionRows.length})'),
                const SizedBox(width: 6),
                _buildFilterChip('power_water', 'Power & Water'),
                const SizedBox(width: 6),
                _buildFilterChip('fan_geyser', 'Fan & Geyser'),
                const SizedBox(width: 6),
                _buildFilterChip('cleaning', 'Room Cleaning'),
                const SizedBox(width: 6),
                _buildFilterChip('food', 'Food / Mess'),
                const SizedBox(width: 6),
                _buildFilterChip('wifi', 'Wi-Fi'),
                const SizedBox(width: 6),
                _buildFilterChip('plumbing', 'Plumbing'),
                const SizedBox(width: 6),
                _buildFilterChip('other', 'Other'),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Complaint Cards List
          if (filtered.isEmpty)
            Container(
              key: const ValueKey('userLogEmptyFilter'),
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.hg.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.hg.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 36,
                    color: context.hg.vacant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _userLogShowResolved
                        ? 'No resolved complaints in $archiveTitle'
                        : 'Zero Matching Complaints',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.hg.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _userLogShowResolved
                        ? 'Complaints you resolve are archived here by the month they were closed.'
                        : _hasLocationFilter
                            ? 'No open complaints for ${_locationScopeSummary()} in this category.'
                            : resolvedScoped.isNotEmpty
                                ? 'All facility issues in this category are clear. Resolved ones are under Resolved.'
                                : 'All facility issues in this category are clear.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.hg.inkMuted,
                    ),
                  ),
                ],
              ),
            )
          else if (showGroups)
            for (final group in groups) ...[
              _buildMonthHeader(
                'userLogMonthHeader_${group.key}',
                group.key,
                group.value.length,
                _userLogShowResolved ? 'resolved' : 'active',
              ),
              ...group.value.map((log) => _buildUserLogCard(log)),
            ]
          else
            ...filtered.map((log) => _buildUserLogCard(log)),
        ],
      ),
    );
  }

  Widget _buildLocationFilter(int scopedCount) {
    final floors = UserLogHelpers.floorsOf(_rooms);
    final roomsOnFloor = _filterFloor == null
        ? const <Map<String, dynamic>>[]
        : UserLogHelpers.roomsOnFloor(_rooms, _filterFloor!);
    final room = _roomById(_filterRoomId);
    final residents = _filterRoomId == null
        ? const <Map<String, dynamic>>[]
        : (_residentsByRoom[_filterRoomId] ?? const <Map<String, dynamic>>[]);

    int logsOnFloor(int floor) => _userLogs
        .where((l) => UserLogHelpers.matchesScope(l, _rooms, floor: floor))
        .length;
    int logsInRoom(String roomId) => _userLogs
        .where((l) => UserLogHelpers.matchesScope(l, _rooms, roomId: roomId))
        .length;

    // Sleek compact inline location strip (keeps 2+ cards immediately above the fold)
    return Container(
      key: const ValueKey('userLogLocationFilter'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: _filterFloor != null ? 10 : 0,
        vertical: _filterFloor != null ? 8 : 0,
      ),
      decoration: _filterFloor != null
          ? BoxDecoration(
              color: context.hg.surfaceTonal,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.hg.border),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                Icon(HgIcons.filter, size: 15, color: context.hg.brand),
                const SizedBox(width: 6),
                _buildScopeChip(
                  key: const ValueKey('filterFloorAll'),
                  label: 'All Floors',
                  selected: _filterFloor == null,
                  onTap: () => _selectFloor(null),
                ),
                for (final f in floors) ...[
                  const SizedBox(width: 6),
                  _buildScopeChip(
                    key: ValueKey('filterFloor_$f'),
                    label:
                        '${UserLogHelpers.floorLabel(f)} (${logsOnFloor(f)})',
                    selected: _filterFloor == f,
                    onTap: () => _selectFloor(f),
                  ),
                ],
                if (_hasLocationFilter) ...[
                  const SizedBox(width: 6),
                  TextButton(
                    key: const ValueKey('filterClearLocation'),
                    onPressed: _clearLocationFilter,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(44, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Clear', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ),
          if (_filterFloor != null) ...[
            const SizedBox(height: 8),
            Text(
              'Rooms on ${UserLogHelpers.floorLabel(_filterFloor!)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.hg.inkSecondary,
              ),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildScopeChip(
                    key: const ValueKey('filterRoomAll'),
                    label: 'All Rooms',
                    selected: _filterRoomId == null,
                    onTap: () => _selectRoom(null),
                  ),
                  for (final r in roomsOnFloor) ...[
                    const SizedBox(width: 6),
                    _buildScopeChip(
                      key: ValueKey('filterRoom_${r['id']}'),
                      label:
                          'Room ${r['room_number']} (${logsInRoom(r['id'] as String)})',
                      selected: _filterRoomId == r['id'],
                      onTap: () => _selectRoom(r['id'] as String),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (room != null) ...[
            const SizedBox(height: 8),
            Text(
              'Residents in Room ${room['room_number']}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.hg.inkSecondary,
              ),
            ),
            const SizedBox(height: 4),
            if (residents.isEmpty)
              Text(
                'No residents are staying in this room right now.',
                key: const ValueKey('filterNoResidents'),
                style: TextStyle(fontSize: 11, color: context.hg.inkMuted),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final r in residents)
                    _buildScopeChip(
                      key: ValueKey('filterResident_${r['id']}'),
                      label: r['name'] as String? ?? 'Resident',
                      selected: _filterResidentId == r['id'],
                      onTap: () => _toggleResident(r['id'] as String),
                    ),
                ],
              ),
          ],
          if (_hasLocationFilter) ...[
            const SizedBox(height: 8),
            Text(
              'Showing $scopedCount of ${_userLogs.length} logs • ${_locationScopeSummary()}',
              key: const ValueKey('filterScopeSummary'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: context.hg.brand,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScopeChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final hg = context.hg;
    return ChoiceChip(
      key: key,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      shape: const StadiumBorder(),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          color: selected ? hg.onBrand : hg.ink,
        ),
      ),
      selected: selected,
      selectedColor: hg.brand,
      backgroundColor: hg.surface,
      side: BorderSide(color: selected ? hg.brand : hg.border),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final hg = context.hg;
    final isSelected = _userLogFilter == key;
    return ChoiceChip(
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      shape: const StadiumBorder(),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          color: isSelected ? hg.onBrand : hg.ink,
        ),
      ),
      selected: isSelected,
      selectedColor: hg.brand,
      backgroundColor: hg.surface,
      side: BorderSide(color: isSelected ? hg.brand : hg.border),
      onSelected: (_) => setState(() => _userLogFilter = key),
    );
  }

  /// Flagship border-free Hostel Ops Ticket Card (zero one-sided colored stripes):
  /// Clean status + category header, Mini-Room Ops Emblem (`HgRoomOpsBadge`) +
  /// Boutique Split-Flap Priority/Done Counter, recessed Bento Ops Stage with
  /// embossed seal when resolved, and tactile `HgSlideToCollect` + stacked glossy
  /// Edit Reminder & WhatsApp orbs.
  Widget _buildUserLogCard(Map<String, dynamic> log) {
    final id = log['id'] as String;
    final title = log['title'] as String? ?? 'Complaint';
    final category = log['category'] as String? ?? 'Facility';
    final room = log['room_number'] as String? ?? '';
    final resident = log['resident_name'] as String? ?? 'Resident';
    final priority = log['priority'] as String? ?? 'Medium';
    final status = log['status'] as String? ?? 'Open';
    final legacyNote = UserLogHelpers.reminderNote(log);
    final reminderAt = UserLogHelpers.parseReminderAt(log['remainder_at']);
    // Reminder content is the issue title. Older logs may carry a separate free-text note; keep showing it.
    final hasLegacyNote =
        legacyNote != 'Follow-up pending' && legacyNote != title;
    final resolved = status.toLowerCase() == 'resolved';
    final remainder = resolved
        ? 'Resolved & Verified'
        : hasLegacyNote
        ? 'Reminder: $legacyNote'
        : (reminderAt == null ? 'No reminder set' : 'Reminder: $title');
    final overdue = UserLogHelpers.isReminderOverdue(log);
    final roomIds = UserLogHelpers.logRoomIds(log, _rooms);
    final floors = <int>{
      for (final r in _rooms)
        if (roomIds.contains(r['id']) && (r['floor_number'] as num?) != null)
          (r['floor_number'] as num).toInt(),
    }.toList()..sort();
    final floorText = floors.isEmpty
        ? ''
        : '${floors.map(UserLogHelpers.floorLabel).join(' / ')} • ';
    final notes = log['notes'] as String? ?? '';

    final hg = context.hg;
    final prioLower = priority.toLowerCase();
    Color priorityColor = hg.warning;
    String prioShort = 'MED';
    if (prioLower == 'high') {
      priorityColor = hg.danger;
      prioShort = 'HIGH';
    } else if (prioLower == 'low') {
      priorityColor = hg.vacant;
      prioShort = 'LOW';
    }

    Color statusColor = hg.danger;
    if (status.toLowerCase() == 'in progress') {
      statusColor = hg.warning;
    }
    if (resolved) statusColor = hg.vacant;

    final Color opsAccent = resolved ? hg.vacant : priorityColor;
    final Color opsTileBg = resolved
        ? (hg.isDark ? const Color(0xFF0C241D) : const Color(0xFFECFDF5))
        : prioLower == 'high'
            ? (hg.isDark ? const Color(0xFF211218) : const Color(0xFFFFF5F7))
            : prioLower == 'low'
                ? (hg.isDark ? const Color(0xFF0E2326) : const Color(0xFFEDF9F7))
                : (hg.isDark ? const Color(0xFF241B0E) : const Color(0xFFFFFBEB));
    final List<Color> opsPlaque = resolved
        ? const [Color(0xFF059669), Color(0xFF10B981)]
        : prioLower == 'high'
            ? const [Color(0xFFBE123C), Color(0xFFE11D48)]
            : prioLower == 'low'
                ? const [Color(0xFF0B6E66), Color(0xFF0FA396)]
                : const [Color(0xFFB45309), Color(0xFFD97706)];

    final Color flapFg = resolved ? hg.vacant : priorityColor;
    final Color flapTop = resolved
        ? (hg.isDark ? const Color(0xFF0A291F) : const Color(0xFFDCFCE7))
        : prioLower == 'high'
            ? (hg.isDark ? const Color(0xFF291319) : const Color(0xFFFFE4E6))
            : prioLower == 'low'
                ? (hg.isDark ? const Color(0xFF0A291F) : const Color(0xFFDCFCE7))
                : (hg.isDark ? const Color(0xFF291E0F) : const Color(0xFFFEF3C7));
    final Color flapBottom = resolved
        ? (hg.isDark ? const Color(0xFF082119) : const Color(0xFFECFDF5))
        : prioLower == 'high'
            ? (hg.isDark ? const Color(0xFF221015) : const Color(0xFFFFF1F2))
            : prioLower == 'low'
                ? (hg.isDark ? const Color(0xFF082119) : const Color(0xFFECFDF5))
                : (hg.isDark ? const Color(0xFF21180B) : const Color(0xFFFFFBEB));

    final Color bentoBg = hg.isDark
        ? const Color(0xFF0A1417)
        : (resolved ? const Color(0xFFF2FBF7) : const Color(0xFFF3F9F8));
    final Color bentoBorder = hg.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : (resolved
            ? const Color(0xFFD1FAE5)
            : overdue
                ? const Color(0xFFFCE0E6)
                : const Color(0xFFE2ECEA));

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: hg.isDark ? null : hg.surface,
        gradient: hg.isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF112024), Color(0xFF0D191D)],
              )
            : null,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hg.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2ECEA),
          width: 1,
        ),
        boxShadow: hg.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x110B4F4A),
                  blurRadius: 22,
                  spreadRadius: -4,
                  offset: Offset(0, 10),
                ),
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Clean Borderless Status + Category Pills on left, Ghost Edit/Delete pinned top-right
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildSoftBadge(
                        label: status,
                        color: statusColor,
                        showDot: true,
                      ),
                      _buildSoftBadge(
                        label: category,
                        color: hg.inkSecondary,
                        neutralBg: hg.surfaceTonal,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('editUserLog_$id'),
                      tooltip: 'Edit complaint',
                      icon: Icon(
                        HgIcons.pencil,
                        size: 16.5,
                        color: hg.brand,
                      ),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () => _openUserLogForm(existing: log),
                    ),
                    IconButton(
                      icon: Icon(
                        HgIcons.trash,
                        size: 16.5,
                        color: hg.inkMuted,
                      ),
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            title: const Text('Delete Log / Complaint?'),
                            content: const Text(
                              'Are you sure you want to permanently delete this entry? This will also cancel any scheduled reminder.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ctx.hg.danger,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );

                        if (confirm == true) {
                          final db = sl<DatabaseService>();
                          await db.deleteUserLog(id);
                          await sl<NotificationService>().cancelNotification(
                            id.hashCode.abs() % 2147483647,
                          );
                          _loadData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Log entry deleted'),
                                backgroundColor: context.hg.danger,
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 11),

            // Row 2: Mini-Room Ops Emblem + Bold Issue Title / Room & Resident + Split-Flap Priority Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                HgRoomOpsBadge(
                  icon: HgIcons.categoryDuotone(category),
                  roomCode: _compactRoomPlaque(room),
                  accent: opsAccent,
                  tileBackground: opsTileBg,
                  plaqueColors: opsPlaque,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTheme.display(
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                          color: hg.ink,
                          height: 1.18,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: hg.brand,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              room.isEmpty
                                  ? floorText.replaceAll(' • ', '')
                                  : '${floorText}Room $room',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: hg.inkSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2.5),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 13,
                            color: hg.inkMuted,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              resident,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: hg.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                HgSplitFlapBadge(
                  mainText: resolved ? '✓' : prioShort,
                  subText: resolved ? 'DONE' : 'PRIORITY',
                  foreground: flapFg,
                  topFlapColor: flapTop,
                  bottomFlapColor: flapBottom,
                  borderColor: flapFg.withValues(alpha: hg.isDark ? 0.34 : 0.24),
                  mainFontSize: resolved ? 20 : 13.5,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Row 3: Recessed Bento Ops Stage (notes + reminder telemetry + embossed seal when resolved)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: bentoBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bentoBorder, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: CustomPaint(
                painter: resolved
                    ? HgPaidSealPainter(
                        color: hg.vacant.withValues(
                          alpha: hg.isDark ? 0.14 : 0.11,
                        ),
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (notes.isNotEmpty) ...[
                        Text(
                          notes,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.38,
                            color: hg.ink,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Divider(
                            height: 1,
                            color: hg.border.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                      Row(
                        children: [
                          Icon(
                            resolved
                                ? HgIcons.checkCircle
                                : Icons.alarm_on_rounded,
                            size: 14.5,
                            color: resolved
                                ? hg.vacant
                                : overdue
                                    ? hg.danger
                                    : hg.warning,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              remainder,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: resolved
                                    ? hg.vacant
                                    : overdue
                                        ? hg.danger
                                        : hg.warning,
                              ),
                            ),
                          ),
                          if (overdue) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: hg.danger,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Overdue',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (reminderAt != null) ...[
                        const SizedBox(height: 4.5),
                        Row(
                          key: ValueKey('reminderTime_$id'),
                          children: [
                            Icon(
                              HgIcons.clock,
                              size: 13,
                              color: hg.inkMuted,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'At ${UserLogHelpers.formatReminderTime(reminderAt)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: hg.inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Row 4: Tactile Slide-or-Tap Resolve Capsule + Glossy Stacked Reminder & WhatsApp Orbs
            Row(
              children: [
                if (status != 'Resolved') ...[
                  Expanded(
                    child: HgSlideToCollect(
                      buttonKey: ValueKey('resolveUserLog_$id'),
                      label: 'Mark Resolved',
                      icon: Icons.check_circle_outline_rounded,
                      height: 44,
                      lightGradient: const [
                        Color(0xFF059669),
                        Color(0xFF10B981),
                      ],
                      darkGradient: const [
                        Color(0xFF10B981),
                        Color(0xFF34D399),
                      ],
                      onCollect: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final db = sl<DatabaseService>();
                        await db.updateUserLog(id, {
                          'status': 'Resolved',
                          'remainder': 'Resolved & Verified',
                          'remainder_text': 'Resolved & Verified',
                          'remainder_at': null,
                        });
                        await sl<NotificationService>().cancelNotification(
                          id.hashCode.abs() % 2147483647,
                        );
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: hg.vacant,
                            content: const Text(
                              'Complaint resolved. Moved to Resolved.',
                            ),
                          ),
                        );
                        if (mounted) _loadData();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildGlossyActionOrb(
                    icon: Icons.edit_calendar_outlined,
                    label: 'Edit Reminder',
                    width: 68,
                    foreground: hg.brand,
                    gradientColors: hg.isDark
                        ? const [Color(0xFF11292C), Color(0xFF0C1E21)]
                        : const [Color(0xFFF0FDFB), Color(0xFFE0F7F4)],
                    borderColor: hg.brand.withValues(
                      alpha: hg.isDark ? 0.34 : 0.24,
                    ),
                    onTap: () => _showEditRemainderDialog(log),
                  ),
                  const SizedBox(width: 6),
                ],
                if (status == 'Resolved') ...[
                  Expanded(
                    child: _buildSculptedReopenCapsule(
                      key: ValueKey('reopenUserLog_$id'),
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await sl<DatabaseService>().updateUserLog(id, {
                          'status': 'Open',
                          'remainder': title,
                          'remainder_text': title,
                        });
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: hg.brand,
                            content: const Text(
                              'Complaint reopened. Moved to Active.',
                            ),
                          ),
                        );
                        if (mounted) _loadData();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                _buildGlossyActionOrb(
                  icon: HgIcons.whatsapp,
                  label: 'WhatsApp',
                  width: status == 'Resolved' ? 88 : 60,
                  foreground: hg.vacant,
                  gradientColors: hg.isDark
                      ? const [Color(0xFF0D2A21), Color(0xFF082018)]
                      : const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                  borderColor: hg.vacant.withValues(
                    alpha: hg.isDark ? 0.34 : 0.28,
                  ),
                  onTap: () => _showUserLogWhatsAppDialog(log),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _compactRoomPlaque(String room) {
    final trimmed = room.trim();
    if (trimmed.isEmpty) return 'GEN';
    if (trimmed.contains(',')) {
      final parts = trimmed
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length > 1) return '${parts.first}+${parts.length - 1}';
    }
    return trimmed;
  }

  Widget _buildSoftBadge({
    Key? key,
    required String label,
    required Color color,
    bool showDot = false,
    bool tabular = false,
    Color? neutralBg,
  }) {
    final hg = context.hg;
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: neutralBg ?? color.withValues(alpha: hg.isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.display(
                fontSize: 10.2,
                fontWeight: FontWeight.w800,
                color: color,
                tabular: tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlossyActionOrb({
    Key? key,
    required IconData icon,
    required String label,
    required double width,
    required Color foreground,
    required List<Color> gradientColors,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    final hg = context.hg;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: width,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: hg.isDark
                ? null
                : [
                    BoxShadow(
                      color: foreground.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                left: 8,
                right: 8,
                child: Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: hg.isDark ? 0.10 : 0.72),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 15.5, color: foreground),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppTheme.display(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: foreground,
                          letterSpacing: 0.05,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSculptedReopenCapsule({
    Key? key,
    required VoidCallback onTap,
  }) {
    final hg = context.hg;
    final gradient = hg.isDark
        ? const [Color(0xFF14B8A6), Color(0xFF2DD4BF)]
        : const [Color(0xFF0B6E66), Color(0xFF0FA396)];
    final fg = hg.isDark ? const Color(0xFF06211F) : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: gradient.last.withValues(alpha: hg.isDark ? 0.24 : 0.30),
                blurRadius: 12,
                spreadRadius: -2,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                left: 12,
                right: 12,
                child: Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.28),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restart_alt_rounded, size: 16.5, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    'Reopen',
                    style: AppTheme.display(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reminder date & time picker for a user log. Shows a calendar tile and a clock
/// tile (each opens its own picker) so it clearly reads as a date/time control,
/// not a text box. The reminder message itself is the issue title + notes.
class _ReminderDateTimeField extends FormField<DateTime?> {
  _ReminderDateTimeField({
    super.key,
    super.initialValue,
    super.validator,
    required Future<DateTime?> Function(DateTime? current) onPickDate,
    required Future<TimeOfDay?> Function(DateTime? current) onPickTime,
  }) : super(
         autovalidateMode: AutovalidateMode.onUserInteraction,
         builder: (state) {
           final hg = state.context.hg;
           final value = state.value;
           final hasError = state.hasError;

           Widget quickPreset(String label, DateTime target) {
             return InkWell(
               onTap: () => state.didChange(target),
               borderRadius: BorderRadius.circular(999),
               child: Container(
                 padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                 decoration: BoxDecoration(
                   color: hg.surfaceTonal,
                   borderRadius: BorderRadius.circular(999),
                   border: Border.all(color: hg.border),
                 ),
                 child: Text(
                   label,
                   style: TextStyle(
                     fontSize: 11,
                     fontWeight: FontWeight.w600,
                     color: hg.inkSecondary,
                   ),
                 ),
               ),
             );
           }

           Widget tile({
             required Key key,
             required IconData icon,
             required String label,
             required String text,
             required VoidCallback onTap,
           }) {
             final borderColor = hasError
                 ? hg.danger
                 : (value == null ? hg.border : hg.brand);
             return Expanded(
               child: InkWell(
                 key: key,
                 borderRadius: BorderRadius.circular(11),
                 onTap: onTap,
                 child: Container(
                   constraints: const BoxConstraints(minHeight: 50),
                   padding: const EdgeInsets.symmetric(
                     horizontal: 10,
                     vertical: 7,
                   ),
                   decoration: BoxDecoration(
                     color: value == null ? hg.surfaceTonal : hg.brandSoft,
                     borderRadius: BorderRadius.circular(11),
                     border: Border.all(color: borderColor),
                   ),
                   child: Row(
                     children: [
                       Icon(icon, size: 20, color: hg.brand),
                       const SizedBox(width: 8),
                       Expanded(
                         child: Column(
                           mainAxisSize: MainAxisSize.min,
                           crossAxisAlignment: CrossAxisAlignment.start,
                           children: [
                             Text(
                               label,
                               style: TextStyle(
                                 fontSize: 10,
                                 color: hg.inkMuted,
                               ),
                             ),
                             Text(
                               text,
                               maxLines: 1,
                               overflow: TextOverflow.ellipsis,
                               style: TextStyle(
                                 fontSize: 12.5,
                                 fontWeight: FontWeight.w600,
                                 color: value == null ? hg.inkMuted : hg.ink,
                               ),
                             ),
                           ],
                         ),
                       ),
                       Icon(
                         Icons.arrow_drop_down_rounded,
                         size: 20,
                         color: hg.inkMuted,
                       ),
                     ],
                   ),
                 ),
               ),
             );
           }

           final now = DateTime.now();
           final tomorrow = now.add(const Duration(days: 1));
           return Column(
             key: const ValueKey('reminderTimeField'),
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Wrap(
                 spacing: 6,
                 runSpacing: 6,
                 children: [
                   quickPreset('In 2 hrs', now.add(const Duration(hours: 2))),
                   quickPreset(
                     'Tomorrow 9 AM',
                     DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9, 0),
                   ),
                   quickPreset(
                     'Tomorrow 5 PM',
                     DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 17, 0),
                   ),
                 ],
               ),
               const SizedBox(height: 8),
               Row(
                 children: [
                   tile(
                     key: const ValueKey('reminderDateTile'),
                     icon: Icons.calendar_month_rounded,
                     label: 'Date',
                     text: value == null
                         ? 'Select date'
                         : UserLogHelpers.formatReminderDate(value),
                     onTap: () async {
                       final d = await onPickDate(state.value);
                       if (d == null || !state.mounted) return;
                       final base =
                           state.value ??
                           DateTime.now().add(const Duration(hours: 1));
                       state.didChange(
                         DateTime(
                           d.year,
                           d.month,
                           d.day,
                           base.hour,
                           base.minute,
                         ),
                       );
                     },
                   ),
                   const SizedBox(width: 8),
                   tile(
                     key: const ValueKey('reminderTimeTile'),
                     icon: Icons.access_time_rounded,
                     label: 'Time',
                     text: value == null
                         ? 'Select time'
                         : UserLogHelpers.formatReminderClock(value),
                     onTap: () async {
                       final t = await onPickTime(state.value);
                       if (t == null || !state.mounted) return;
                       final base = state.value ?? DateTime.now();
                       state.didChange(
                         DateTime(
                           base.year,
                           base.month,
                           base.day,
                           t.hour,
                           t.minute,
                         ),
                       );
                     },
                   ),
                   if (value != null)
                     IconButton(
                       key: const ValueKey('reminderTimeClear'),
                       tooltip: 'Clear reminder',
                       icon: Icon(Icons.close_rounded, size: 20, color: hg.inkSecondary),
                       onPressed: () => state.didChange(null),
                     ),
                 ],
               ),
               if (hasError)
                 Padding(
                   padding: const EdgeInsets.only(top: 6, left: 4),
                   child: Text(
                     state.errorText!,
                     style: TextStyle(
                       fontSize: 12,
                       color: hg.danger,
                     ),
                   ),
                 ),
             ],
           );
         },
       );
}
