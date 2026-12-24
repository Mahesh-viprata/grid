import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/vacating_policy.dart';
import '../../../../core/utils/form_helpers.dart';
import '../../../../core/widgets/hg_building_tower.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_room_blueprint_preview.dart';
import '../../../../core/widgets/phone_form_field.dart';
import '../../../../core/constants/indian_states.dart';
import '../../../../core/services/location_service.dart';
import '../../../settings_hub/data/models/property_model.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';
import '../../../settings_hub/presentation/bloc/settings_bloc.dart';

class SetupWizardPage extends StatefulWidget {
  const SetupWizardPage({super.key});

  @override
  State<SetupWizardPage> createState() => _SetupWizardPageState();
}

class _SetupWizardPageState extends State<SetupWizardPage> {
  int _currentStep = 0;
  bool _isLoading = false;

  // Step 1: Property Identity
  final _step1FormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _upiController = TextEditingController();
  final _addressController = TextEditingController();
  final _locationController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _stateFocusNode = FocusNode();
  final _pincodeController = TextEditingController();
  double? _latitude;
  double? _longitude;
  bool _isDetectingLocation = false;
  int _reminderWindowDays = 4;
  int _graceDays = 3;
  double _dailyLateFine = 50.0;

  // Step 2: Rooms & Beds
  final _step2FormKey = GlobalKey<FormState>();
  final _roomNumberController = TextEditingController();
  final _rentController = TextEditingController();
  int _floorNumber = 1;
  int _sharingType = 1; // 1 to 4 (defaults to 1-Share per Captain directive)
  bool _isAc = false;

  final List<Map<String, dynamic>> _rooms = [];
  final List<Map<String, dynamic>> _beds = [];
  final Set<int> _expandedFloors = {1, 2, 3, 4, 5, 6, 7};

  // Step 2: Floors & Sharing Structure
  final List<Map<String, dynamic>> _floors = [
    {'number': 1, 'name': '1st Floor'},
    {'number': 2, 'name': '2nd Floor'},
  ];
  final _totalFloorsController = TextEditingController();
  bool _includeGroundFloor = false;
  bool _hasSubRooms = false;
  bool _isFloorsLocked = false;
  final ScrollController _mainScrollController = ScrollController();
  final _flatUnitController = TextEditingController();
  final _subRoomController = TextEditingController();
  final List<Map<String, dynamic>> _sharingConfigs = [
    {'sharing': 1, 'label': '1-Share (Single)', 'enabled': true, 'rent': 10000.0, 'controller': TextEditingController(text: '10000')},
    {'sharing': 2, 'label': '2-Share (Double)', 'enabled': true, 'rent': 9000.0, 'controller': TextEditingController(text: '9000')},
    {'sharing': 3, 'label': '3-Share (Triple)', 'enabled': true, 'rent': 8000.0, 'controller': TextEditingController(text: '8000')},
    {'sharing': 4, 'label': '4-Share (Quad)', 'enabled': true, 'rent': 7000.0, 'controller': TextEditingController(text: '7000')},
    {'sharing': 5, 'label': '5-Share (Dorm)', 'enabled': true, 'rent': 6000.0, 'controller': TextEditingController(text: '6000')},
  ];

  // Step 3: Policies & House Rules (Key-Value pairs, max 15 rules)
  final _step3FormKey = GlobalKey<FormState>();
  final _securityDepositController = TextEditingController();
  final _noticePeriodController = TextEditingController(text: '15');

  /// Whether the hostel enforces a vacating notice period (off = 0 days).
  bool _noticeEnabled = true;

  int get _noticeDaysValue {
    if (!_noticeEnabled) return VacatingPolicy.noNotice;
    final v = int.tryParse(_noticePeriodController.text.trim());
    return (v == null || v < 1) ? VacatingPolicy.defaultDays : v;
  }

  /// Only ACTIVE rules count towards the 15-rule cap.
  int get _activeRulesCount => VacatingPolicy.activeCount(_houseRules);

  /// Keeps the vacating-notice rule wording and active state in step with the
  /// notice period the owner entered.
  void _syncNoticePolicy() {
    VacatingPolicy.applyToRules(_houseRules, _noticeDaysValue);
    for (final r in _houseRules) {
      if (VacatingPolicy.isPolicyRule(r)) r['is_enabled'] = _noticeEnabled;
    }
  }

  void _setNoticeEnabled(bool enabled) {
    if (enabled && !_noticeEnabled && _activeRulesCount >= VacatingPolicy.maxActiveRules) {
      _showErrorSnackBar('Maximum 15 active House Rules reached. Turn off a rule to activate another.');
      return;
    }
    setState(() {
      _noticeEnabled = enabled;
      final v = int.tryParse(_noticePeriodController.text.trim());
      if (enabled && (v == null || v < 1)) {
        _noticePeriodController.text = VacatingPolicy.defaultDays.toString();
      }
      _syncNoticePolicy();
    });
  }

  void _toggleHouseRule(Map<String, dynamic> rule, bool enable) {
    if (VacatingPolicy.isPolicyRule(rule)) {
      _setNoticeEnabled(enable);
      return;
    }
    if (enable && _activeRulesCount >= VacatingPolicy.maxActiveRules) {
      _showErrorSnackBar('Maximum 15 active House Rules reached. Turn off a rule to activate another.');
      return;
    }
    setState(() => rule['is_enabled'] = enable);
  }
  final Set<String> _expandedRules = {};

  final List<Map<String, dynamic>> _houseRules = [
    {
      'id': 'rule_cleanliness',
      'rule_key': 'cleanliness',
      'title': 'Cleanliness & Hygiene',
      'description': 'You have agreed to maintain cleanliness in rooms and shared areas, properly dispose of food waste, and conserve water and electricity.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_substance_ban',
      'rule_key': 'substance_ban',
      'title': 'Alcohol / Smoking / Substance',
      'description': 'You have agreed to zero tolerance for smoking, drinking alcohol, or consuming illegal substances anywhere inside the hostel premises.',
      'fine_amount': 0.0,
      'action_type': 'eviction',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_curfew_noise',
      'rule_key': 'curfew_noise',
      'title': 'Loud Music Post 10:30 PM',
      'description': 'You have agreed to observe quiet hours after 10:30 PM with no loud music, shouting, or corridor disturbance that disrupts sleep or study.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_linen_damage',
      'rule_key': 'linen_damage',
      'title': 'Linen / Property Damage',
      'description': 'You have agreed that any tear, burn, ink stain, or permanent damage to hostel mattresses, bedsheets, pillows, or furniture requires repair cost.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_overnight_guest',
      'rule_key': 'overnight_guest',
      'title': 'Unauthorized Overnight Guest',
      'description': 'You have agreed that friends or outside visitors are not permitted to stay overnight without prior warden pass and payment of guest stay charges.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_heater_stove',
      'rule_key': 'heater_stove',
      'title': 'Illegal High-Watt Heater / Stove',
      'description': 'You have agreed that cooking appliances, electric stoves, and high-wattage water immersion rods are strictly prohibited in bedrooms for fire safety.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_physical_fight',
      'rule_key': 'physical_fight',
      'title': 'Physical Fight / Altercation',
      'description': 'You have agreed to zero tolerance for physical violence, abusive arguments, or harassment, resulting in immediate deposit forfeiture and eviction.',
      'fine_amount': 0.0,
      'action_type': 'eviction',
      'is_enabled': false,
      'is_custom': false,
    },
    {
      'id': 'rule_vacating_notice',
      'rule_key': 'vacating_notice',
      'title': '15-Day Vacating Notice',
      'description': 'You have agreed to serve at least 15 days written departure notice to qualify for full security deposit refund upon checkout.',
      'fine_amount': 0.0,
      'action_type': 'policy',
      'is_enabled': false,
      'is_custom': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _syncNoticePolicy();
    _loadInitialDefaults();
  }

  void _loadInitialDefaults() {
    // Rooms start empty per Captain directive (no auto-generated dummy rooms 101/102)
    _totalFloorsController.text = '2';
    _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
    final activeConfig = _sharingConfigs.firstWhere((s) => s['sharing'] == _sharingType, orElse: () => _sharingConfigs.first);
    final defaultRent = (activeConfig['rent'] as num?)?.toInt() ?? 10000;
    _rentController.text = defaultRent.toString();
  }

  String _suggestNextRoomNumber(int floor) {
    final floorRooms = _rooms.where((r) => r['floor_number'] == floor).toList();
    if (floorRooms.isEmpty) {
      if (floor == 0) return 'G01';
      return '${floor}01';
    }

    int maxSeq = 0;
    for (final room in floorRooms) {
      final roomNumStr = (room['room_number'] as String).trim();
      if (floor == 0 && (roomNumStr.startsWith('G') || roomNumStr.startsWith('g'))) {
        final seq = int.tryParse(roomNumStr.substring(1));
        if (seq != null && seq > maxSeq) maxSeq = seq;
      } else {
        final parsed = int.tryParse(roomNumStr);
        if (parsed != null) {
          final prefix = floor * 100;
          if (parsed >= prefix && parsed < prefix + 100) {
            final seq = parsed - prefix;
            if (seq > maxSeq) maxSeq = seq;
          } else if (parsed > maxSeq) {
            maxSeq = parsed;
          }
        }
      }
    }

    final nextSeq = maxSeq + 1;
    if (floor == 0) {
      return 'G${nextSeq.toString().padLeft(2, '0')}';
    }
    if (nextSeq < 10) {
      return '${floor}0$nextSeq';
    } else {
      return '$floor$nextSeq';
    }
  }

  void _addRoomInternal({
    required int floor,
    required String roomNumber,
    required int sharing,
    required double rent,
    required bool isAc,
  }) {
    final roomId = 'room_${floor}_$roomNumber';
    if (_rooms.any((r) => r['id'] == roomId)) return;

    _rooms.add({
      'id': roomId,
      'floor_number': floor,
      'room_number': roomNumber,
      'sharing_type': sharing,
      'monthly_rent': rent,
      'is_ac': isAc ? 1 : 0,
    });

    for (int i = 0; i < sharing; i++) {
      String label;
      String bedLabel;
      if (roomNumber.contains('-')) {
        label = '${i + 1}';
        bedLabel = '$roomNumber-$label';
      } else {
        label = i < 26 ? String.fromCharCode(65 + i) : '${i + 1}';
        bedLabel = '$roomNumber-$label';
      }
      final bedId = 'bed_${roomId}_$label';
      _beds.add({
        'id': bedId,
        'room_id': roomId,
        'bed_label': bedLabel,
        'status': 'available',
        'resident_id': null,
      });
    }
  }

  void _onAddRoomPressed() {
    if (_hasSubRooms) {
      _updateSubRoomAutoLabel();
    }
    final isValid = _step2FormKey.currentState?.validate() ?? false;
    final roomNum = _roomNumberController.text.trim();
    if (isValid) {
      final defaultRent = (_sharingConfigs.firstWhere((s) => s['sharing'] == _sharingType, orElse: () => {})['rent'] as num?)?.toDouble() ?? 6500.0;
      final rent = double.tryParse(_rentController.text.trim()) ?? defaultRent;
      final roomId = 'room_${_floorNumber}_$roomNum';

      if (_rooms.any((r) => r['id'] == roomId)) {
        _showErrorSnackBar('Room $roomNum on Floor $_floorNumber already added!');
        return;
      }

      setState(() {
        _expandedFloors.add(_floorNumber);
        _addRoomInternal(
          floor: _floorNumber,
          roomNumber: roomNum,
          sharing: _sharingType,
          rent: rent,
          isAc: _isAc,
        );

        if (_hasSubRooms) {
          final curSub = _subRoomController.text.trim().toUpperCase();
          if (curSub.length == 1 && curSub.codeUnitAt(0) >= 65 && curSub.codeUnitAt(0) < 90) {
            _subRoomController.text = String.fromCharCode(curSub.codeUnitAt(0) + 1);
            _updateSubRoomAutoLabel();
          }
        } else {
          // Pre-fill next room on this floor
          _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
        }
      });

      _showSuccessSnackBar(
        'Room $roomNum added with $_sharingType beds!',
        duration: const Duration(seconds: 1),
      );
    }
  }

  String _floorOrdinalName(int num) {
    if (num == 0) return 'Ground Floor';
    if (num == 1) return '1st Floor';
    if (num == 2) return '2nd Floor';
    if (num == 3) return '3rd Floor';
    return '${num}th Floor';
  }

  void _generateFloorsCount(int count) {
    if (count < 1 || count > 50) {
      _showErrorSnackBar('Please enter a valid floor count between 1 and 50');
      return;
    }

    final newFloors = <Map<String, dynamic>>[];
    if (_includeGroundFloor) {
      newFloors.add({'number': 0, 'name': 'Ground Floor'});
      for (int i = 1; i < count; i++) {
        newFloors.add({'number': i, 'name': _floorOrdinalName(i)});
      }
    } else {
      for (int i = 1; i <= count; i++) {
        newFloors.add({'number': i, 'name': _floorOrdinalName(i)});
      }
    }

    // If identical floors are already configured, inform the user
    final bool isAlreadyConfigured = _floors.length == newFloors.length &&
        List.generate(_floors.length, (i) => i).every((i) =>
            _floors[i]['number'] == newFloors[i]['number'] &&
            _floors[i]['name'] == newFloors[i]['name']);

    if (isAlreadyConfigured) {
      setState(() {
        _isFloorsLocked = true;
      });
      _showSuccessSnackBar('$count floors have already been created.');
      return;
    }

    final newFloorNumbers = newFloors.map((f) => f['number'] as int).toSet();
    final droppedFloorsWithRooms = _rooms
        .where((r) => !newFloorNumbers.contains(r['floor_number'] as int))
        .map((r) => r['floor_number'] as int)
        .toSet();

    if (droppedFloorsWithRooms.isNotEmpty) {
      final affectedRoomsCount = _rooms.where((r) => droppedFloorsWithRooms.contains(r['floor_number'])).length;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
              SizedBox(width: 8),
              Expanded(child: Text('Floors Have Configured Rooms')),
            ],
          ),
          content: Text(
            'Regenerating to $count floors will remove ${droppedFloorsWithRooms.length} floor(s) which contain $affectedRoomsCount configured room(s). '
            'Are you sure you want to proceed and delete these rooms?',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.roseNotice,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _applyGeneratedFloors(newFloors, dropRooms: true);
              },
              child: const Text('Yes, Regenerate & Delete'),
            ),
          ],
        ),
      );
      return;
    }

    _applyGeneratedFloors(newFloors, dropRooms: false);
  }

  void _applyGeneratedFloors(List<Map<String, dynamic>> newFloors, {required bool dropRooms}) {
    setState(() {
      final newFloorNumbers = newFloors.map((f) => f['number'] as int).toSet();
      if (dropRooms) {
        final removedRoomIds = _rooms.where((r) => !newFloorNumbers.contains(r['floor_number'] as int)).map((r) => r['id'] as String).toSet();
        _rooms.removeWhere((r) => !newFloorNumbers.contains(r['floor_number'] as int));
        _beds.removeWhere((b) => removedRoomIds.contains(b['room_id']));
      } else {
        // Preserve any existing floors that have rooms
        for (final existing in _floors) {
          final num = existing['number'] as int;
          if (_rooms.any((r) => r['floor_number'] == num) && !newFloors.any((f) => f['number'] == num)) {
            newFloors.add(existing);
          }
        }
      }

      newFloors.sort((a, b) => (a['number'] as int).compareTo(b['number'] as int));
      _floors.clear();
      _floors.addAll(newFloors);
      _expandedFloors.addAll(_floors.map((f) => f['number'] as int));

      if (!_floors.any((f) => f['number'] == _floorNumber) && _floors.isNotEmpty) {
        _floorNumber = _floors.first['number'] as int;
      }
      _isFloorsLocked = true;
      _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
    });

    _showSuccessSnackBar('Created ${_floors.length} floors successfully!');
  }

  void _removeConfiguredFloor(int floorNum) {
    final floorRooms = _rooms.where((r) => r['floor_number'] == floorNum).toList();
    if (floorRooms.isNotEmpty) {
      final floorObj = _floors.firstWhere((f) => f['number'] == floorNum, orElse: () => {'name': 'Floor $floorNum'});
      final floorName = floorObj['name'] as String;
      final bedCount = _beds.where((b) => floorRooms.any((r) => r['id'] == b['room_id'])).length;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
              SizedBox(width: 8),
              Expanded(child: Text('Delete Floor & Rooms?')),
            ],
          ),
          content: Text(
            '$floorName has ${floorRooms.length} configured room(s) and $bedCount bed(s). '
            'Are you sure you want to remove this floor? All configured rooms and beds on this floor will be deleted.',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.roseNotice,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                _forceDeleteFloorAndRooms(floorNum);
              },
              child: const Text('Yes, Delete Floor & Rooms'),
            ),
          ],
        ),
      );
      return;
    }
    _forceDeleteFloorAndRooms(floorNum);
  }

  void _forceDeleteFloorAndRooms(int floorNum) {
    setState(() {
      final removedRoomIds = _rooms.where((r) => r['floor_number'] == floorNum).map((r) => r['id'] as String).toSet();
      _rooms.removeWhere((r) => r['floor_number'] == floorNum);
      _beds.removeWhere((b) => removedRoomIds.contains(b['room_id']));
      _floors.removeWhere((fl) => fl['number'] == floorNum);
      _expandedFloors.remove(floorNum);

      if (!_floors.any((f) => f['number'] == _floorNumber) && _floors.isNotEmpty) {
        _floorNumber = _floors.first['number'] as int;
      }
    });
    _showSuccessSnackBar('Floor and its configured rooms removed successfully.');
  }

  void _addNewSharingType() {
    final maxSharing = _sharingConfigs.fold<int>(0, (prev, cfg) => (cfg['sharing'] as int) > prev ? (cfg['sharing'] as int) : prev);
    if (maxSharing >= 10) {
      _showContactAdminDialog();
      return;
    }
    setState(() {
      final nextSharing = maxSharing + 1;
      final calculatedRent = 11000 - (nextSharing * 1000);
      final defaultRent = (calculatedRent < 1000 ? 1000 : calculatedRent).toDouble();
      _sharingConfigs.add({
        'sharing': nextSharing,
        'label': '$nextSharing-Share ($nextSharing Beds)',
        'enabled': true,
        'rent': defaultRent,
        'controller': TextEditingController(text: defaultRent.toInt().toString()),
        'is_custom': true,
      });
    });
    _showSuccessSnackBar('Added ${_sharingConfigs.last['sharing']}-Sharing option!');
  }

  void _showContactAdminDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.support_agent_rounded, color: AppColors.primary, size: 24),
            SizedBox(width: 10),
            Expanded(child: Text('Contact HostelGrid Admin')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Standard setup allows up to 10-Share rooms. '
              'If your PG or hostel requires large-capacity dormitories with 11 or more beds (e.g. 12-share, 16-share dorms), '
              'our administrator can activate an enterprise dormitory profile for your property.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.email_outlined, size: 16, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text('support@hostelgrid.in', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain)),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.phone_outlined, size: 16, color: AppColors.secondary),
                      SizedBox(width: 8),
                      Text('+91 98765 43210 (Support Desk)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size(80, 40),
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _onToggleSharingConfig(Map<String, dynamic> cfg, bool isEnabled) {
    final sharingNum = cfg['sharing'] as int;
    final sharingRooms = _rooms.where((r) => r['sharing_type'] == sharingNum).toList();

    if (!isEnabled && sharingRooms.isNotEmpty) {
      final bedCount = _beds.where((b) => sharingRooms.any((r) => r['id'] == b['room_id'])).length;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
              SizedBox(width: 8),
              Expanded(child: Text('Disable Sharing Model?')),
            ],
          ),
          content: Text(
            'There are ${sharingRooms.length} configured room(s) and $bedCount bed(s) using $sharingNum-sharing. '
            'Disabling this model will delete those configured rooms. Are you sure you want to remove them?',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.roseNotice,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  final removedRoomIds = _rooms.where((r) => r['sharing_type'] == sharingNum).map((r) => r['id'] as String).toSet();
                  _rooms.removeWhere((r) => r['sharing_type'] == sharingNum);
                  _beds.removeWhere((b) => removedRoomIds.contains(b['room_id']));
                  cfg['enabled'] = false;
                });
                _showSuccessSnackBar('Disabled $sharingNum-sharing and removed its rooms.');
              },
              child: const Text('Yes, Delete Rooms'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      cfg['enabled'] = isEnabled;
      if (!_sharingConfigs.any((s) => s['enabled'] == true)) {
        cfg['enabled'] = true;
        _showErrorSnackBar('At least 1 sharing model must be enabled!');
      }
    });
  }

  void _removeSharingType(int sharingNum) {
    final sharingRooms = _rooms.where((r) => r['sharing_type'] == sharingNum).toList();
    if (sharingRooms.isNotEmpty) {
      final bedCount = _beds.where((b) => sharingRooms.any((r) => r['id'] == b['room_id'])).length;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
              SizedBox(width: 8),
              Expanded(child: Text('Remove Sharing Model?')),
            ],
          ),
          content: Text(
            'There are ${sharingRooms.length} configured room(s) and $bedCount bed(s) using $sharingNum-sharing. '
            'Removing this sharing model will delete those configured rooms. Are you sure?',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.roseNotice,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  final removedRoomIds = _rooms.where((r) => r['sharing_type'] == sharingNum).map((r) => r['id'] as String).toSet();
                  _rooms.removeWhere((r) => r['sharing_type'] == sharingNum);
                  _beds.removeWhere((b) => removedRoomIds.contains(b['room_id']));
                  _sharingConfigs.removeWhere((s) => s['sharing'] == sharingNum);
                });
                _showSuccessSnackBar('Removed $sharingNum-sharing and its configured rooms.');
              },
              child: const Text('Yes, Delete Rooms'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() {
      _sharingConfigs.removeWhere((s) => s['sharing'] == sharingNum);
    });
    _showSuccessSnackBar('Removed $sharingNum-sharing.');
  }

  void _onToggleSubRoomsMode(bool value) {
    if (!value) {
      final subRooms = _rooms.where((r) => (r['room_number'] as String).contains('-')).toList();
      if (subRooms.isNotEmpty) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.amberDues, size: 24),
                SizedBox(width: 8),
                Expanded(child: Text('Sub-Rooms Already Added')),
              ],
            ),
            content: Text(
              'You have configured ${subRooms.length} sub-room(s) (e.g. 101-A, 101-B). '
              'Turning off Sub-Rooms mode requires choosing how to handle them:\n\n'
              '• Convert: Turns 101-A, 101-B into normal rooms (101, 102...) with standard beds.\n'
              '• Delete: Permanently removes all sub-rooms and their beds.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _convertSubRoomsToStandard();
                },
                child: const Text('Convert to Normal Rooms'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.roseNotice,
                  minimumSize: const Size(0, 40),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _deleteSubRooms();
                },
                child: const Text('Delete Sub-Rooms'),
              ),
            ],
          ),
        );
        return;
      }
    }

    setState(() {
      _hasSubRooms = value;
      if (_hasSubRooms) {
        _flatUnitController.text = '${_floorNumber}01';
        _updateSubRoomAutoLabel();
      } else {
        _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
      }
    });
  }

  void _convertSubRoomsToStandard() {
    setState(() {
      _hasSubRooms = false;
      _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);

      final floorNumbers = _rooms.map((r) => r['floor_number'] as int).toSet();
      for (final floor in floorNumbers) {
        final floorRooms = _rooms.where((r) => r['floor_number'] == floor).toList();
        int seq = 1;
        for (final room in floorRooms) {
          final oldRoomNumber = room['room_number'] as String;
          if (oldRoomNumber.contains('-')) {
            final oldRoomId = room['id'] as String;
            final newRoomNum = '${floor}0$seq';
            final newRoomId = 'room_${floor}_$newRoomNum';
            seq++;

            room['room_number'] = newRoomNum;
            room['id'] = newRoomId;

            final roomBeds = _beds.where((b) => b['room_id'] == oldRoomId).toList();
            for (int i = 0; i < roomBeds.length; i++) {
              final bed = roomBeds[i];
              final label = i < 26 ? String.fromCharCode(65 + i) : '${i + 1}';
              bed['room_id'] = newRoomId;
              bed['id'] = 'bed_${newRoomId}_$label';
              bed['bed_label'] = '$newRoomNum-$label';
            }
          }
        }
      }
    });
    _showSuccessSnackBar('Converted sub-rooms to standard sequential rooms!');
  }

  void _deleteSubRooms() {
    setState(() {
      _hasSubRooms = false;
      _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);

      final removedRoomIds = _rooms.where((r) => (r['room_number'] as String).contains('-')).map((r) => r['id'] as String).toSet();
      _rooms.removeWhere((r) => (r['room_number'] as String).contains('-'));
      _beds.removeWhere((b) => removedRoomIds.contains(b['room_id']));
    });
    _showSuccessSnackBar('Deleted configured sub-rooms.');
  }

  void _updateSubRoomAutoLabel() {
    if (_hasSubRooms) {
      final unit = _flatUnitController.text.trim();
      final sub = _subRoomController.text.trim();
      if (unit.isNotEmpty && sub.isNotEmpty) {
        _roomNumberController.text = '$unit-$sub';
      } else if (unit.isNotEmpty) {
        _roomNumberController.text = unit;
      }
    }
  }



  Future<void> _removeRoom(String roomId) async {
    final room = _rooms.firstWhere((r) => r['id'] == roomId, orElse: () => {});
    final roomNumber = room['room_number'] ?? 'Room';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $roomNumber?'),
        content: Text('Are you sure you want to delete $roomNumber and all its configured beds?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() {
        _rooms.removeWhere((r) => r['id'] == roomId);
        _beds.removeWhere((b) => b['room_id'] == roomId);
      });
      _showSuccessSnackBar('$roomNumber deleted.');
    }
  }

  void _editRoom(Map<String, dynamic> room) {
    final roomId = room['id'] as String;
    final editRoomNumberController = TextEditingController(text: room['room_number'] as String);
    final editRentController = TextEditingController(text: (room['monthly_rent'] as num).toInt().toString());
    int editFloor = room['floor_number'] as int;
    int editSharing = room['sharing_type'] as int;
    bool editIsAc = (room['is_ac'] as int) == 1;
    final formKey = GlobalKey<FormState>();

    showHgModalSheet<void>(
      context: context,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final hg = context.hg;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: hg.brandSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.edit_rounded, color: hg.brand, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Edit Room ${room['room_number']}',
                              style: AppTheme.display(fontSize: 18, fontWeight: FontWeight.w700, color: hg.ink),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: hg.inkSecondary),
                          onPressed: () => Navigator.pop(bottomSheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: _floors.any((f) => f['number'] == editFloor) ? editFloor : (_floors.isNotEmpty ? _floors.first['number'] as int : 1),
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Floor'),
                            items: _floors
                                .map((f) => DropdownMenuItem(value: f['number'] as int, child: Text(f['name'] as String, overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) => setModalState(() => editFloor = v ?? 1),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: editRoomNumberController,
                            decoration: const InputDecoration(labelText: 'Room No *'),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter room no' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            key: const Key('edit_room_sharing_dropdown'),
                            initialValue: _sharingConfigs.where((s) => s['enabled'] == true).any((s) => s['sharing'] == editSharing)
                                ? editSharing
                                : (_sharingConfigs.any((s) => s['enabled'] == true)
                                    ? _sharingConfigs.firstWhere((s) => s['enabled'] == true)['sharing'] as int
                                    : 2),
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Sharing'),
                            items: _sharingConfigs
                                .where((s) => s['enabled'] == true)
                                .map((s) => DropdownMenuItem(value: s['sharing'] as int, child: Text('${s['sharing']} Sharing', overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) {
                              setModalState(() {
                                editSharing = v ?? 2;
                                final cfg = _sharingConfigs.firstWhere((s) => s['sharing'] == editSharing, orElse: () => {});
                                if (cfg['rent'] != null) {
                                  editRentController.text = (cfg['rent'] as num).toInt().toString();
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: editRentController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Rent (₹) *', prefixText: '₹'),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rent' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      title: const Text('Air Conditioned (AC Room)'),
                      value: editIsAc,
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setModalState(() => editIsAc = v),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(bottomSheetContext),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (formKey.currentState?.validate() ?? false) {
                                final newRoomNum = editRoomNumberController.text.trim();
                                final newRent = double.tryParse(editRentController.text.trim()) ?? 6500.0;
                                final targetRoomId = 'room_${editFloor}_$newRoomNum';

                                if (targetRoomId != roomId && _rooms.any((r) => r['id'] == targetRoomId)) {
                                  _showErrorSnackBar('Room $newRoomNum on Floor $editFloor already exists!');
                                  return;
                                }

                                setState(() {
                                  room['room_number'] = newRoomNum;
                                  room['floor_number'] = editFloor;
                                  room['sharing_type'] = editSharing;
                                  room['monthly_rent'] = newRent;
                                  room['is_ac'] = editIsAc ? 1 : 0;
                                  room['id'] = targetRoomId;

                                  final existingBeds = _beds.where((b) => b['room_id'] == roomId).toList();
                                  _beds.removeWhere((b) => b['room_id'] == roomId);

                                  const labels = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
                                  for (int i = 0; i < editSharing; i++) {
                                    final label = i < labels.length ? labels[i] : '${i + 1}';
                                    final bedLabel = '$newRoomNum-$label';
                                    final newBedId = 'bed_${targetRoomId}_$label';

                                    String status = 'available';
                                    String? residentId;
                                    if (i < existingBeds.length) {
                                      status = existingBeds[i]['status'] as String;
                                      residentId = existingBeds[i]['resident_id'] as String?;
                                    }

                                    _beds.add({
                                      'id': newBedId,
                                      'room_id': targetRoomId,
                                      'bed_label': bedLabel,
                                      'status': status,
                                      'resident_id': residentId,
                                    });
                                  }
                                });

                                Navigator.pop(bottomSheetContext);
                                _showSuccessSnackBar('Room $newRoomNum updated successfully!');
                              }
                            },
                            child: const Text('Save Changes'),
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
      },
    );
  }

  void _cloneFloor(int srcFloor) {
    final srcRooms = _rooms.where((r) => r['floor_number'] == srcFloor).toList()
      ..sort((a, b) => (a['room_number'] as String).compareTo(b['room_number'] as String));

    if (srcRooms.isEmpty) {
      _showErrorSnackBar('Floor $srcFloor has no rooms to clone. Add rooms first!');
      return;
    }

    final otherFloors = _floors.where((fl) => fl['number'] != srcFloor).toList();
    if (otherFloors.isEmpty) {
      _showErrorSnackBar('No other floors configured. Add more floors in Building Floors above first!');
      return;
    }

    final selectedTargetFloors = otherFloors.map((fl) => fl['number'] as int).toSet();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.copy_rounded, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Clone Floor $srcFloor Template',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textMain),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(bottomSheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Replicate all ${srcRooms.length} rooms from Floor $srcFloor to selected floors. Room numbers will be auto-adjusted (e.g. 101 → 201, 301).',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),

                  // Source template preview
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Source Template (Floor $srcFloor):',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMain),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: srcRooms.map((r) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'Room ${r['room_number']} (${r['sharing_type']}S • ₹${(r['monthly_rent'] as num).toInt()})',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Select Target Floors to Clone to:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                  ),
                  const SizedBox(height: 8),

                  ...otherFloors.map((fl) {
                    final flNum = fl['number'] as int;
                    final flName = fl['name'] as String;
                    final existingRooms = _rooms.where((r) => r['floor_number'] == flNum).length;
                    final isChecked = selectedTargetFloors.contains(flNum);

                    return CheckboxListTile(
                      value: isChecked,
                      activeColor: AppColors.primary,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        flName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textMain),
                      ),
                      subtitle: Text(
                        existingRooms > 0
                            ? '$existingRooms existing rooms (duplicate room numbers skipped)'
                            : 'Will generate ${srcRooms.length} rooms',
                        style: TextStyle(
                          fontSize: 11,
                          color: existingRooms > 0 ? AppColors.amberDues : AppColors.textSecondary,
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          if (val == true) {
                            selectedTargetFloors.add(flNum);
                          } else {
                            selectedTargetFloors.remove(flNum);
                          }
                        });
                      },
                    );
                  }),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(bottomSheetContext),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: selectedTargetFloors.isEmpty
                              ? null
                              : () {
                                  int totalCloned = 0;
                                  setState(() {
                                    for (final targetFloor in selectedTargetFloors) {
                                      _expandedFloors.add(targetFloor);
                                      for (final srcRoom in srcRooms) {
                                        final srcRoomNum = srcRoom['room_number'] as String;
                                        String targetRoomNum;
                                        if (srcRoomNum.startsWith('$srcFloor')) {
                                          final suffix = srcRoomNum.substring('$srcFloor'.length);
                                          targetRoomNum = '$targetFloor$suffix';
                                        } else {
                                          targetRoomNum = '${targetFloor}0$srcRoomNum';
                                        }

                                        final targetRoomId = 'room_${targetFloor}_$targetRoomNum';
                                        final existingIdx = _rooms.indexWhere((r) => r['id'] == targetRoomId);
                                        final isAcVal = (srcRoom['is_ac'] == 1 || srcRoom['is_ac'] == true) ? 1 : 0;
                                        if (existingIdx != -1) {
                                          _rooms[existingIdx]['is_ac'] = isAcVal;
                                          _rooms[existingIdx]['monthly_rent'] = (srcRoom['monthly_rent'] as num).toDouble();
                                          _rooms[existingIdx]['sharing_type'] = srcRoom['sharing_type'] as int;
                                          totalCloned++;
                                        } else {
                                          _addRoomInternal(
                                            floor: targetFloor,
                                            roomNumber: targetRoomNum,
                                            sharing: srcRoom['sharing_type'] as int,
                                            rent: (srcRoom['monthly_rent'] as num).toDouble(),
                                            isAc: isAcVal == 1,
                                          );
                                          totalCloned++;
                                        }
                                      }
                                    }
                                  });

                                  Navigator.pop(bottomSheetContext);
                                  _showSuccessSnackBar(
                                    'Cloned Floor $srcFloor template! Generated $totalCloned rooms across ${selectedTargetFloors.length} floors.',
                                  );
                                },
                          child: Text('Clone to ${selectedTargetFloors.length} Floors'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _goToStep(int step) {
    setState(() => _currentStep = step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_mainScrollController.hasClients) {
        _mainScrollController.jumpTo(0.0);
      }
    });
  }

  Future<void> _completeSetup() async {
    if (_floors.isEmpty) {
      _showErrorSnackBar('At least 1 floor is required!');
      _goToStep(1);
      return;
    }

    if (_rooms.isEmpty) {
      _showErrorSnackBar('At least 1 room is required!');
      _goToStep(1);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final deposit = double.tryParse(_securityDepositController.text.trim()) ?? 5000.0;
      final noticeDays = _noticeDaysValue;

      final property = PropertyModel(
        id: 'prop_1',
        name: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Sunrise Luxury PG',
        phone: _phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : '9876543210',
        upiId: _upiController.text.trim(),
        reminderWindowDays: _reminderWindowDays,
        graceDays: _graceDays,
        dailyLateFine: _dailyLateFine,
        noticePeriodDays: noticeDays,
        houseRules: _houseRules
            .where((r) => r['is_enabled'] == true)
            .map((r) => '${r['title']}: ${r['description']}')
            .join('\n'),
        address: _addressController.text.trim(),
        location: _locationController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        pincode: _pincodeController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
      );

      final dbService = sl<DatabaseService>();
      await dbService.completeInitialSetup(
        property: property,
        rooms: _rooms,
        beds: _beds,
        residents: [],
        dues: [],
        houseRules: _houseRules,
        sharingConfigs: _sharingConfigs,
        clearExisting: true,
      );

      // Commit default security deposit and setup completion flag
      await sl<SharedPrefsService>().setString('default_security_deposit', deposit.toString());
      await sl<SharedPrefsService>().setBool('is_setup_completed', true);

      // Refresh BLoC singletons to reflect the newly seeded property & zero dues
      if (sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
      if (sl.isRegistered<DashboardBloc>()) {
        sl<DashboardBloc>().add(const LoadDashboardMetrics());
      }
      if (sl.isRegistered<BedMatrixBloc>()) {
        sl<BedMatrixBloc>().add(const LoadBedMatrix());
      }
      if (sl.isRegistered<SettingsBloc>()) {
        sl<SettingsBloc>().add(const LoadSettings());
      }

      if (mounted) {
        _showSuccessSnackBar(
          'Welcome to ${property.name}! Setup completed successfully.',
        );
        final hasAppPin = sl<SharedPrefsService>().getBool('has_app_pin') ?? false;
        if (!hasAppPin) {
          try {
            context.go('/pin-setup');
          } catch (_) {
            context.go('/');
          }
        } else {
          context.go('/');
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Setup failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.roseNotice,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessSnackBar(String message, {Duration duration = const Duration(seconds: 2)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.secondary,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _mainScrollController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _addressController.dispose();
    _locationController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _stateFocusNode.dispose();
    _pincodeController.dispose();
    _roomNumberController.dispose();
    _rentController.dispose();
    _securityDepositController.dispose();
    _noticePeriodController.dispose();
    _totalFloorsController.dispose();
    _flatUnitController.dispose();
    _subRoomController.dispose();
    for (final cfg in _sharingConfigs) {
      (cfg['controller'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  Future<void> _autoFillCurrentLocation() async {
    setState(() => _isDetectingLocation = true);
    try {
      final locService = sl<LocationService>();
      final result = await locService.fetchCurrentLocation();

      if (!mounted) return;

      if (result.latitude != null && result.longitude != null) {
        setState(() {
          _latitude = result.latitude;
          _longitude = result.longitude;
          if (result.address.isNotEmpty) _addressController.text = result.address;
          if (result.location.isNotEmpty) _locationController.text = result.location;
          if (result.city.isNotEmpty) _cityController.text = result.city;
          if (result.state.isNotEmpty) _stateController.text = result.state;
          if (result.pincode.isNotEmpty) _pincodeController.text = result.pincode;
        });

        if (result.isSuccess) {
          _showSuccessSnackBar('Live location & address fetched successfully!');
        } else {
          _showErrorSnackBar(result.errorMessage ?? 'Coordinates captured.');
        }
      } else {
        _showErrorSnackBar(result.errorMessage ?? 'Unable to detect GPS location.');
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Location error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingLocation = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: Text(
          'HostelGrid Onboarding',
          style: AppTheme.display(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: hg.ink,
          ),
        ),
        backgroundColor: hg.surface,
        iconTheme: IconThemeData(color: hg.ink),
        elevation: 0,
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: hg.brandSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Step ${_currentStep + 1} of 4',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hg.brand,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : SafeArea(
              child: Column(
                children: [
                  _buildStepHeader(isDark),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _mainScrollController,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(20),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.03, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: KeyedSubtree(
                          key: ValueKey<int>(_currentStep),
                          child: _buildCurrentStepContent(isDark),
                        ),
                      ),
                    ),
                  ),
                  _buildBottomNavigationActions(isDark),
                ],
              ),
            ),
    );
  }

  Widget _buildStepHeader(bool isDark) {
    final hg = context.hg;
    final progress = (_currentStep + 1) / 4.0;
    return Container(
      decoration: BoxDecoration(
        color: hg.surface,
        border: Border(bottom: BorderSide(color: hg.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: progress),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (_, val, _) => LinearProgressIndicator(
                value: val,
                minHeight: 4.5,
                backgroundColor: hg.surfaceTonal,
                valueColor: AlwaysStoppedAnimation<Color>(hg.brand),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStepIndicator(0, '1. Property', HgIcons.buildings, isDark),
              _buildStepDivider(0, isDark),
              _buildStepIndicator(1, '2. Rooms', HgIcons.bed, isDark),
              _buildStepDivider(1, isDark),
              _buildStepIndicator(2, '3. Rules', Icons.gavel_rounded, isDark),
              _buildStepDivider(2, isDark),
              _buildStepIndicator(3, '4. Confirm', HgIcons.checkCircle, isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int stepIndex, String title, IconData icon, bool isDark) {
    final hg = context.hg;
    final isActive = _currentStep == stepIndex;
    final isDone = _currentStep > stepIndex;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (stepIndex < _currentStep) {
            _goToStep(stepIndex);
          }
        },
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDone
                    ? hg.vacant
                    : (isActive ? hg.brand : hg.surfaceTonal),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDone
                      ? hg.vacant
                      : (isActive ? hg.brand : hg.border),
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                isDone ? Icons.check_rounded : icon,
                size: 18,
                color: (isActive || isDone)
                    ? (isDone ? Colors.white : hg.onBrand)
                    : hg.inkMuted,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: isActive ? hg.brand : (isDone ? hg.ink : hg.inkMuted),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepDivider(int afterStep, bool isDark) {
    final hg = context.hg;
    final isDone = _currentStep > afterStep;
    return Container(
      width: 18,
      height: 2,
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDone ? hg.vacant : hg.border,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildCurrentStepContent(bool isDark) {
    switch (_currentStep) {
      case 0:
        return _buildStep1PropertyIdentity(isDark);
      case 1:
        return _buildStep2RoomsAndBeds(isDark);
      case 2:
        return _buildStep3PoliciesAndRules(isDark);
      case 3:
        return _buildStep4ConfirmationReview(isDark);
      default:
        return const SizedBox.shrink();
    }
  }

  // STEP 1: PROPERTY IDENTITY
  Widget _buildStep1PropertyIdentity(bool isDark) {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hostel Identity & Rules',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextMain : AppColors.textMain,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Set up your hostel name and default reminder rules. You can change these anytime in Settings.',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    decoration: InputDecoration(
                      labelText: 'Hostel / PG Name *',
                      hintText: 'e.g. Sunrise Luxury PG',
                      prefixIcon: const Icon(Icons.business_rounded, color: AppColors.primary),
                      fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PhoneFormField(
                    controller: _phoneController,
                    isRequired: false,
                    fieldName: 'Owner phone',
                    style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    decoration: InputDecoration(
                      labelText: 'Owner / Contact Phone *',
                      hintText: 'e.g. 9876543210 (10 digits)',
                      prefixIcon: const Icon(Icons.phone_rounded, color: AppColors.primary),
                      counterText: '',
                      fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _upiController,
                    style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    decoration: InputDecoration(
                      labelText: 'UPI ID for Rent QR (Optional)',
                      hintText: 'e.g. hostelgrid@okaxis or yourname@upi',
                      prefixIcon: const Icon(Icons.qr_code_rounded, color: AppColors.primary),
                      fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // CARD: HOSTEL ADDRESS & LOCATION
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Hostel Address & Location',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkTextMain : AppColors.textMain,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_latitude != null && _longitude != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer.withAlpha(80),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded, size: 12, color: AppColors.secondary),
                              const SizedBox(width: 4),
                              Text(
                                'GPS: ${_latitude!.toStringAsFixed(2)}, ${_longitude!.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Specify physical property address for resident records, police verification, and navigation.',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // GPS Fetch Live Location button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('wizard_use_current_location_btn'),
                      onPressed: _isDetectingLocation ? null : _autoFillCurrentLocation,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: _isDetectingLocation
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                            )
                          : const Icon(Icons.my_location_rounded, size: 18),
                      label: Text(
                        _isDetectingLocation ? 'Fetching Live Location...' : 'Fetch Live Location',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Building and street address
                  TextFormField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Building & Street Address',
                      hintText: 'e.g. #14, 2nd Cross, Near Metro Station',
                      prefixIcon: Icon(Icons.signpost_outlined, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Locality / Area
                  TextFormField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: 'Hostel Locality / Area',
                      hintText: 'e.g. Marathahalli or Hitec City',
                      prefixIcon: Icon(Icons.place_outlined, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // City & State Row
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cityWidget = TextFormField(
                        controller: _cityController,
                        decoration: const InputDecoration(
                          labelText: 'City',
                          hintText: 'e.g. Bengaluru',
                          prefixIcon: Icon(Icons.location_city_outlined, color: AppColors.primary),
                        ),
                      );

                      final stateWidget = RawAutocomplete<String>(
                        textEditingController: _stateController,
                        focusNode: _stateFocusNode,
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          if (textEditingValue.text.isEmpty) {
                            return const Iterable<String>.empty();
                          }
                          return kIndianStates.where((String state) {
                            return state.toLowerCase().contains(textEditingValue.text.toLowerCase());
                          });
                        },
                        fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                          return TextFormField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: const InputDecoration(
                              labelText: 'State',
                              hintText: 'e.g. Karnataka',
                              prefixIcon: Icon(Icons.map_outlined, color: AppColors.primary),
                            ),
                          );
                        },
                        optionsViewBuilder: (context, onSelected, options) {
                          return Align(
                            alignment: Alignment.topLeft,
                            child: Material(
                              elevation: 4.0,
                              borderRadius: BorderRadius.circular(10),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 200, maxWidth: 260),
                                child: ListView.builder(
                                  padding: EdgeInsets.zero,
                                  shrinkWrap: true,
                                  itemCount: options.length,
                                  itemBuilder: (context, index) {
                                    final option = options.elementAt(index);
                                    return InkWell(
                                      onTap: () => onSelected(option),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        child: Text(option, style: const TextStyle(fontSize: 13)),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      );

                      if (constraints.maxWidth < 280) {
                        return Column(
                          children: [
                            cityWidget,
                            const SizedBox(height: 14),
                            stateWidget,
                          ],
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: cityWidget),
                          const SizedBox(width: 12),
                          Expanded(child: stateWidget),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Pincode
                  TextFormField(
                    controller: _pincodeController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Pincode (6 Digits)',
                      hintText: 'e.g. 560037',
                      prefixIcon: Icon(Icons.local_post_office_outlined, color: AppColors.primary),
                      counterText: '',
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty && !RegExp(r'^\d{6}$').hasMatch(v.trim())) {
                        return 'Enter valid 6-digit Indian pincode';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _buildDueAutomationSection(isDark),
        ],
      ),
    );
  }

  // DUE AUTOMATION & LATE FINES SECTION
  Widget _buildDueAutomationSection(bool isDark) {
    return Card(
      color: isDark ? AppColors.darkCard : AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.bolt_rounded, color: AppColors.primary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Due Automation & Late Fines',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkTextMain : AppColors.textMain,
                        ),
                      ),
                      Text(
                        '1-tap WhatsApp reminders & grace rules',
                        style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 1. Reminder Window
            _buildReminderSelector(isDark),
            const SizedBox(height: 16),
            Divider(color: isDark ? AppColors.darkBorder : AppColors.border, height: 1),
            const SizedBox(height: 16),

            // 2. Grace Period
            _buildGracePeriodSelector(isDark),
            const SizedBox(height: 16),
            Divider(color: isDark ? AppColors.darkBorder : AppColors.border, height: 1),
            const SizedBox(height: 16),

            // 3. Daily Late Fine
            _buildLateFineSelector(isDark),
            const SizedBox(height: 18),

            // 4. Visual Automation Timeline Lifecycle Card
            _buildAutomationTimelineCard(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderSelector(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Pre-Due Reminder Window',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.primary.withAlpha(50)),
              ),
              child: Text(
                '$_reminderWindowDays Days Prior',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Prepares 1-tap WhatsApp payment reminders and alerts you before the rent due date.',
          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildPresetChip(
              label: '2 Days',
              isSelected: _reminderWindowDays == 2,
              onTap: () => setState(() => _reminderWindowDays = 2),
              selectedColor: AppColors.primary,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '3 Days ★',
              isSelected: _reminderWindowDays == 3,
              onTap: () => setState(() => _reminderWindowDays = 3),
              selectedColor: AppColors.primary,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '4 Days',
              isSelected: _reminderWindowDays == 4,
              onTap: () => setState(() => _reminderWindowDays = 4),
              selectedColor: AppColors.primary,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '7 Days',
              isSelected: _reminderWindowDays == 7,
              onTap: () => setState(() => _reminderWindowDays = 7),
              selectedColor: AppColors.primary,
              isDark: isDark,
            ),
            _buildStepper(
              value: _reminderWindowDays,
              min: 1,
              max: 7,
              suffix: 'd',
              isDark: isDark,
              onDecrement: _reminderWindowDays > 1 ? () => setState(() => _reminderWindowDays--) : null,
              onIncrement: _reminderWindowDays < 7 ? () => setState(() => _reminderWindowDays++) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGracePeriodSelector(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Grace Period Window',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : AppColors.amberContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.amberDues.withAlpha(50)),
              ),
              child: Text(
                _graceDays == 0 ? 'No Grace' : '$_graceDays Days Grace',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.amberDues),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Buffer period where residents can pay without incurring any late fee.',
          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildPresetChip(
              label: '0 Days',
              isSelected: _graceDays == 0,
              onTap: () => setState(() => _graceDays = 0),
              selectedColor: AppColors.amberDues,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '2 Days',
              isSelected: _graceDays == 2,
              onTap: () => setState(() => _graceDays = 2),
              selectedColor: AppColors.amberDues,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '3 Days ★',
              isSelected: _graceDays == 3,
              onTap: () => setState(() => _graceDays = 3),
              selectedColor: AppColors.amberDues,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '5 Days',
              isSelected: _graceDays == 5,
              onTap: () => setState(() => _graceDays = 5),
              selectedColor: AppColors.amberDues,
              isDark: isDark,
            ),
            _buildStepper(
              value: _graceDays,
              min: 0,
              max: 7,
              suffix: 'd',
              isDark: isDark,
              onDecrement: _graceDays > 0 ? () => setState(() => _graceDays--) : null,
              onIncrement: _graceDays < 7 ? () => setState(() => _graceDays++) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLateFineSelector(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Daily Late Fine Penalty',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _dailyLateFine == 0
                    ? (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle)
                    : (isDark ? const Color(0xFF3B1219) : AppColors.roseContainer),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _dailyLateFine == 0
                      ? (isDark ? AppColors.darkBorder : AppColors.border)
                      : AppColors.roseNotice.withAlpha(50),
                ),
              ),
              child: Text(
                _dailyLateFine == 0 ? 'No Late Fine' : '₹${_dailyLateFine.toInt()} / Day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _dailyLateFine == 0 ? (isDark ? AppColors.darkTextSecondary : AppColors.textMuted) : AppColors.roseNotice,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Daily penalty automatically accrued after the grace period ends.',
          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildPresetChip(
              label: '₹0 (None)',
              isSelected: _dailyLateFine == 0,
              onTap: () => setState(() => _dailyLateFine = 0),
              selectedColor: AppColors.secondary,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '₹25/d',
              isSelected: _dailyLateFine == 25,
              onTap: () => setState(() => _dailyLateFine = 25),
              selectedColor: AppColors.roseNotice,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '₹50/d ★',
              isSelected: _dailyLateFine == 50,
              onTap: () => setState(() => _dailyLateFine = 50),
              selectedColor: AppColors.roseNotice,
              isDark: isDark,
            ),
            _buildPresetChip(
              label: '₹100/d',
              isSelected: _dailyLateFine == 100,
              onTap: () => setState(() => _dailyLateFine = 100),
              selectedColor: AppColors.roseNotice,
              isDark: isDark,
            ),
            _buildStepper(
              value: _dailyLateFine.toInt(),
              min: 0,
              max: 200,
              prefix: '₹',
              isDark: isDark,
              onDecrement: _dailyLateFine >= 25 ? () => setState(() => _dailyLateFine -= 25) : null,
              onIncrement: _dailyLateFine <= 175 ? () => setState(() => _dailyLateFine += 25) : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPresetChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color selectedColor,
    bool isDark = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? selectedColor
              : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? selectedColor
                : (isDark ? AppColors.darkBorder : AppColors.border),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _buildStepper({
    required int value,
    required int min,
    required int max,
    String prefix = '',
    String suffix = '',
    VoidCallback? onDecrement,
    VoidCallback? onIncrement,
    bool isDark = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onDecrement,
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.remove_rounded,
                size: 18,
                color: onDecrement != null
                    ? (isDark ? AppColors.darkTextMain : AppColors.textMain)
                    : (isDark ? const Color(0xFF475569) : AppColors.borderLight),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$prefix$value$suffix',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isDark ? AppColors.darkTextMain : AppColors.textMain,
              ),
            ),
          ),
          InkWell(
            onTap: onIncrement,
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.add_rounded,
                size: 18,
                color: onIncrement != null
                    ? (isDark ? AppColors.darkTextMain : AppColors.textMain)
                    : (isDark ? const Color(0xFF475569) : AppColors.borderLight),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutomationTimelineCard(bool isDark) {
    const dueDay = 5; // standard reference day
    final reminderDay = (dueDay - _reminderWindowDays) > 0 ? (dueDay - _reminderWindowDays) : 1;
    final graceEndDay = dueDay + _graceDays;
    final fineStartDay = graceEndDay + 1;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF162032) : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  const Icon(Icons.timeline_rounded, size: 16, color: AppColors.primary),
                  Text(
                    'Live Automation Timeline',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Example: Rent on 5th',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Horizontal scrollable timeline nodes to prevent RenderFlex overflow
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTimelineNode(
                  icon: Icons.notifications_active_rounded,
                  title: 'Reminder',
                  subtext: '${reminderDay}th (-${_reminderWindowDays}d)',
                  color: AppColors.primary,
                  bgColor: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                  isDark: isDark,
                ),
                _buildTimelineArrow(),
                _buildTimelineNode(
                  icon: Icons.calendar_today_rounded,
                  title: 'Rent Due',
                  subtext: '${dueDay}th',
                  color: AppColors.secondary,
                  bgColor: isDark ? const Color(0xFF1E293B) : AppColors.secondaryContainer,
                  isDark: isDark,
                ),
                _buildTimelineArrow(),
                _buildTimelineNode(
                  icon: Icons.hourglass_bottom_rounded,
                  title: 'Grace',
                  subtext: _graceDays > 0 ? 'Till ${graceEndDay}th' : '0 Days',
                  color: AppColors.amberDues,
                  bgColor: isDark ? const Color(0xFF1E293B) : AppColors.amberContainer,
                  isDark: isDark,
                ),
                _buildTimelineArrow(),
                _buildTimelineNode(
                  icon: Icons.warning_amber_rounded,
                  title: 'Late Fine',
                  subtext: _dailyLateFine > 0 ? '${fineStartDay}th (+₹${_dailyLateFine.toInt()})' : 'None',
                  color: _dailyLateFine > 0 ? AppColors.roseNotice : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                  bgColor: _dailyLateFine > 0
                      ? (isDark ? const Color(0xFF3B1219) : AppColors.roseContainer)
                      : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Friendly reminder pings on ${reminderDay}th. Rent due on ${dueDay}th. Free grace buffer ends on ${graceEndDay}th. '
                    '${_dailyLateFine > 0 ? '₹${_dailyLateFine.toInt()}/day penalty starts accumulating on the ${fineStartDay}th.' : 'No late penalty charged.'}',
                    style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineNode({
    required IconData icon,
    required String title,
    required String subtext,
    required Color color,
    required Color bgColor,
    bool isDark = false,
  }) {
    return SizedBox(
      width: 68,
      child: Column(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: bgColor,
            child: Icon(icon, size: 13, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextMain : AppColors.textMain,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtext,
            style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineArrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Icon(Icons.arrow_forward_rounded, size: 12, color: AppColors.borderLight),
    );
  }

  // STEP 2: ROOMS & BUILDING INVENTORY ARCHITECTURE
  Widget _buildStep2RoomsAndBeds(bool isDark) {
    final activeSharingsCount = _sharingConfigs.where((s) => s['enabled'] == true).length;

    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Rooms & Bed Inventory',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_rooms.length} Rooms • ${_beds.length} Beds',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Configure your floors, sharing types, and rooms. Clone floor layouts to populate multiple floors in seconds.',
            style: TextStyle(fontSize: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          // CARD 1: BUILDING FLOORS MANAGEMENT
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.apartment_rounded, color: AppColors.primary, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Building Floors',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_floors.length} Floors',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : Colors.black),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF132B29) : AppColors.primaryContainer.withAlpha(80),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.primary.withAlpha(60)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '2 Floors (1st Floor, 2nd Floor) are pre-filled by default. You can adjust the floor count or generate new floors anytime.',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: isDark ? AppColors.darkTextMain : Colors.black),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Single unified Quick Setup by Floor Count (1-tap generator)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.flash_on_rounded, size: 16, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Set Building Floors',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enter total floors count to generate all floors in one tap (e.g. 5 creates Floors 1 to 5).',
                          style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            if (constraints.maxWidth < 360) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: _totalFloorsController,
                                          enabled: !_isFloorsLocked,
                                          style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            labelText: 'Number of Floors',
                                            hintText: 'e.g. 5',
                                            prefixIcon: const Icon(Icons.apartment_rounded, color: AppColors.primary, size: 20),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                            fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                                          ),
                                        ),
                                      ),
                                      if (_isFloorsLocked) ...[
                                        const SizedBox(width: 8),
                                        IconButton(
                                          key: const Key('edit_floors_button'),
                                          icon: const Icon(Icons.edit_rounded, color: AppColors.primary, size: 22),
                                          tooltip: 'Edit Building Floors',
                                          onPressed: () => setState(() => _isFloorsLocked = false),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (!_isFloorsLocked) ...[
                                    const SizedBox(height: 8),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        final count = int.tryParse(_totalFloorsController.text.trim()) ?? 0;
                                        _generateFloorsCount(count);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        minimumSize: const Size(0, 44),
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                      ),
                                      icon: const Icon(Icons.add_task_rounded, size: 18),
                                      label: const Text('Create Floors'),
                                    ),
                                  ],
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _totalFloorsController,
                                    enabled: !_isFloorsLocked,
                                    style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Number of Floors',
                                      hintText: 'e.g. 5',
                                      prefixIcon: const Icon(Icons.apartment_rounded, color: AppColors.primary, size: 20),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (_isFloorsLocked)
                                  OutlinedButton.icon(
                                    key: const Key('edit_floors_button'),
                                    onPressed: () => setState(() => _isFloorsLocked = false),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: AppColors.primary),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    icon: const Icon(Icons.edit_rounded, size: 18, color: AppColors.primary),
                                    label: const Text('Edit Floors'),
                                  )
                                else
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      final count = int.tryParse(_totalFloorsController.text.trim()) ?? 0;
                                      _generateFloorsCount(count);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(0, 48),
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.add_task_rounded, size: 18),
                                    label: const Text('Create Floors'),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => setState(() => _includeGroundFloor = !_includeGroundFloor),
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            children: [
                              Checkbox(
                                value: _includeGroundFloor,
                                activeColor: AppColors.primary,
                                onChanged: (v) => setState(() => _includeGroundFloor = v ?? false),
                              ),
                              Expanded(
                                child: Text(
                                  'Include Ground Floor (Ground, 1st, 2nd...)',
                                  style: TextStyle(fontSize: 12.5, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                  maxLines: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  HgBuildingTower(
                    floors: _floors.map((fl) {
                      final floorNum = fl['number'] as int;
                      final floorName = fl['name'] as String;
                      final flRooms = _rooms.where((r) => r['floor_number'] == floorNum).toList();
                      final flBeds = flRooms.fold<int>(
                        0,
                        (sum, r) => sum + ((r['sharing_type'] as int?) ?? 2),
                      );
                      return HgBuildingFloorInfo(
                        floorNumber: floorNum,
                        label: '$floorName (${flRooms.length} rooms)',
                        roomCount: flRooms.length,
                        bedCount: flBeds,
                      );
                    }).toList(),
                    selectedFloor: _floorNumber,
                    onSelectFloor: (floorNum) {
                      setState(() {
                        _floorNumber = floorNum;
                        _roomNumberController.text = _suggestNextRoomNumber(floorNum);
                      });
                    },
                    onRemoveFloor: _floors.length > 1 ? _removeConfiguredFloor : null,
                    onAddFloor: () {
                      final nextTotal = _floors.length + 1;
                      _totalFloorsController.text = '$nextTotal';
                      _generateFloorsCount(nextTotal);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // CARD 2: SHARING TYPES & PRICING
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF382A14) : AppColors.amberContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.people_outline_rounded, color: AppColors.amberDues, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Sharing Types & Rents',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF132B29) : AppColors.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$activeSharingsCount Active',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.secondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enable the sharing models your hostel operates. Default base rent will pre-fill when adding rooms.',
                    style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    margin: const EdgeInsets.only(top: 6, bottom: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF382A14) : AppColors.amberContainer.withAlpha(60),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.amberDues.withAlpha(60)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lightbulb_outline_rounded, size: 16, color: AppColors.amberDues),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Default rent amounts are pre-filled based on typical market rates. You can edit them anytime based on your hostel\'s needs.',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ..._sharingConfigs.map((cfg) {
                    final isEnabled = cfg['enabled'] as bool;
                    final sharingNum = cfg['sharing'] as int;
                    final label = cfg['label'] as String;
                    final controller = cfg['controller'] as TextEditingController;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isEnabled
                            ? (isDark ? AppColors.darkSurface : AppColors.surface)
                            : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isEnabled ? AppColors.primary.withAlpha(90) : (isDark ? AppColors.darkBorder : AppColors.border),
                          width: isEnabled ? 1.5 : 1.0,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _onToggleSharingConfig(cfg, !isEnabled),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isEnabled,
                                activeColor: AppColors.primary,
                                onChanged: (v) => _onToggleSharingConfig(cfg, v ?? false),
                              ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: isEnabled
                                        ? (isDark ? AppColors.darkTextMain : AppColors.textMain)
                                        : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                  ),
                                ),
                                Text(
                                  '$sharingNum beds per room',
                                  style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 95,
                            child: TextFormField(
                              controller: controller,
                              enabled: isEnabled,
                              style: TextStyle(color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(5),
                              ],
                              decoration: InputDecoration(
                                labelText: 'Base Rent',
                                hintText: 'e.g. ${(cfg['rent'] as num).toInt()}',
                                prefixText: '₹',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                fillColor: isDark ? AppColors.darkCard : AppColors.surface,
                              ),
                              onChanged: (v) {
                                final parsed = double.tryParse(v.trim());
                                if (parsed != null) {
                                  cfg['rent'] = parsed;
                                  if (cfg['sharing'] == _sharingType) {
                                    setState(() {
                                      _rentController.text = v.trim();
                                    });
                                  }
                                }
                              },
                            ),
                          ),
                          if (cfg['is_custom'] == true) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.roseNotice),
                              onPressed: () => _removeSharingType(sharingNum),
                              tooltip: 'Remove $sharingNum-sharing',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
                  }),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final maxSharing = _sharingConfigs.fold<int>(0, (prev, cfg) => (cfg['sharing'] as int) > prev ? (cfg['sharing'] as int) : prev);
                      if (maxSharing < 10) {
                        return OutlinedButton.icon(
                          onPressed: _addNewSharingType,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 18, color: AppColors.primary),
                          label: Text(
                            '+ Add Higher Sharing (${maxSharing + 1}-Share, up to 10-Share)',
                            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
                          ),
                        );
                      }
                      return Container(
                        key: const Key('contact_admin_sharing_card'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.support_agent_rounded, color: AppColors.primary, size: 20),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '10-Share Limit Reached',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  key: const Key('contact_admin_sharing_button'),
                                  onPressed: _showContactAdminDialog,
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: AppColors.primary),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    minimumSize: const Size(0, 36),
                                  ),
                                  icon: const Icon(Icons.headset_mic_rounded, size: 14, color: AppColors.primary),
                                  label: const Text('Contact Admin', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'HostelGrid standard configuration supports up to 10-Share dormitories. If your property requires larger dormitories (11+ beds), please contact administrator to activate custom enterprise dorm options.',
                              style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Standard configurations support up to 10-Share. Contact admin for higher capacities.',
                    style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // OPTIONAL ARCHITECTURE MODE: FLATS / UNITS WITH SUB-ROOMS
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _hasSubRooms
                  ? (isDark ? const Color(0xFF28183F) : AppColors.purpleContainer)
                  : (isDark ? AppColors.darkCard : AppColors.surface),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _hasSubRooms ? AppColors.purpleAdvance : (isDark ? AppColors.darkBorder : AppColors.border),
                width: _hasSubRooms ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _hasSubRooms
                        ? (isDark ? const Color(0xFF3F2766) : AppColors.purpleAdvance.withAlpha(30))
                        : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _hasSubRooms ? Icons.holiday_village_rounded : Icons.meeting_room_rounded,
                    color: _hasSubRooms ? AppColors.purpleAdvance : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Does this hostel have Flats / Units with Sub-Rooms?',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _hasSubRooms
                            ? 'Sub-Rooms Mode Active: Flat 101 has Bedroom 101-A (3-share) and Bedroom 101-B (2-share).'
                            : 'Standard Mode: Regular rooms (Room 101, 102) with beds (101-A, 101-B).',
                        style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const Key('sub_rooms_mode_switch'),
                  value: _hasSubRooms,
                  activeThumbColor: AppColors.purpleAdvance,
                  onChanged: _onToggleSubRoomsMode,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // CARD 3: ADD NEW ROOM
          if (_floors.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.layers_clear_rounded, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Please set your building floors above and tap "Create Floors" to start adding rooms and beds.',
                      style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Card(
              color: isDark ? AppColors.darkCard : AppColors.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hasSubRooms ? 'Add Sub-Room Configuration' : 'Add New Room',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    ),
                    const SizedBox(height: 12),
                    if (!_hasSubRooms) ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              key: ValueKey(_floorNumber),
                              initialValue: _floors.any((f) => f['number'] == _floorNumber) ? _floorNumber : (_floors.isNotEmpty ? _floors.first['number'] as int : 1),
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Floor'),
                              items: _floors
                                  .map((f) => DropdownMenuItem(value: f['number'] as int, child: Text(f['name'] as String, overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (v) => setState(() {
                                _floorNumber = v ?? 1;
                                _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
                              }),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _roomNumberController,
                              keyboardType: TextInputType.text,
                              decoration: const InputDecoration(
                                labelText: 'Room No *',
                                hintText: 'e.g. 101',
                                prefixIcon: Icon(Icons.meeting_room_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter room no' : null,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 360) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DropdownButtonFormField<int>(
                                  key: ValueKey(_floorNumber),
                                  initialValue: _floors.any((f) => f['number'] == _floorNumber) ? _floorNumber : (_floors.isNotEmpty ? _floors.first['number'] as int : 1),
                                  isExpanded: true,
                                  decoration: const InputDecoration(labelText: 'Floor'),
                                  items: _floors
                                      .map((f) => DropdownMenuItem(value: f['number'] as int, child: Text(f['name'] as String, overflow: TextOverflow.ellipsis)))
                                      .toList(),
                                  onChanged: (v) => setState(() {
                                    _floorNumber = v ?? 1;
                                    _flatUnitController.text = '${_floorNumber}01';
                                    _updateSubRoomAutoLabel();
                                  }),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _flatUnitController,
                                        keyboardType: TextInputType.text,
                                        decoration: const InputDecoration(
                                          labelText: 'Flat / Unit *',
                                          hintText: 'e.g. 101',
                                          prefixIcon: Icon(Icons.domain_rounded),
                                        ),
                                        onChanged: (v) => _updateSubRoomAutoLabel(),
                                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter flat/unit' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _subRoomController,
                                        keyboardType: TextInputType.text,
                                        decoration: const InputDecoration(
                                          labelText: 'Sub-Room *',
                                          hintText: 'e.g. A, B',
                                          prefixIcon: Icon(Icons.bed_rounded),
                                        ),
                                        onChanged: (v) => _updateSubRoomAutoLabel(),
                                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter sub-room' : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<int>(
                                  key: ValueKey(_floorNumber),
                                  initialValue: _floors.any((f) => f['number'] == _floorNumber) ? _floorNumber : (_floors.isNotEmpty ? _floors.first['number'] as int : 1),
                                  isExpanded: true,
                                  decoration: const InputDecoration(labelText: 'Floor'),
                                  items: _floors
                                      .map((f) => DropdownMenuItem(value: f['number'] as int, child: Text(f['name'] as String, overflow: TextOverflow.ellipsis)))
                                      .toList(),
                                  onChanged: (v) => setState(() {
                                    _floorNumber = v ?? 1;
                                    _flatUnitController.text = '${_floorNumber}01';
                                    _updateSubRoomAutoLabel();
                                  }),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _flatUnitController,
                                  keyboardType: TextInputType.text,
                                  decoration: const InputDecoration(
                                    labelText: 'Flat / Unit *',
                                    hintText: 'e.g. 101',
                                    prefixIcon: Icon(Icons.domain_rounded),
                                  ),
                                  onChanged: (v) => _updateSubRoomAutoLabel(),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter flat/unit' : null,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _subRoomController,
                                  keyboardType: TextInputType.text,
                                  decoration: const InputDecoration(
                                    labelText: 'Sub-Room *',
                                    hintText: 'e.g. A, B',
                                    prefixIcon: Icon(Icons.bed_rounded),
                                  ),
                                  onChanged: (v) => _updateSubRoomAutoLabel(),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter sub-room' : null,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.purpleContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Sub-Room: Room ${_roomNumberController.text.isNotEmpty ? _roomNumberController.text : "${_flatUnitController.text}-${_subRoomController.text}"} on Floor $_floorNumber',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.purpleAdvance),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          key: ValueKey(_sharingType),
                          initialValue: _sharingConfigs.where((s) => s['enabled'] == true).any((s) => s['sharing'] == _sharingType)
                              ? _sharingType
                              : (_sharingConfigs.any((s) => s['enabled'] == true)
                                  ? _sharingConfigs.firstWhere((s) => s['enabled'] == true)['sharing'] as int
                                  : 2),
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Sharing'),
                          items: _sharingConfigs
                              .where((s) => s['enabled'] == true)
                              .map((s) => DropdownMenuItem(value: s['sharing'] as int, child: Text('${s['sharing']} Sharing', overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) {
                            setState(() {
                              _sharingType = v ?? 2;
                              final cfg = _sharingConfigs.firstWhere((s) => s['sharing'] == _sharingType, orElse: () => {});
                              if (cfg['rent'] != null) {
                                _rentController.text = (cfg['rent'] as num).toInt().toString();
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _rentController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(5),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Rent (₹)',
                            hintText: 'e.g. 6500',
                            prefixText: '₹ ',
                            prefixIcon: Icon(Icons.currency_rupee_rounded),
                          ),
                          validator: (v) {
                            if (v != null && v.trim().isNotEmpty) {
                              final parsed = double.tryParse(v.trim());
                              if (parsed == null || parsed <= 0) return 'Enter valid rent';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Air Conditioned (AC Room)'),
                    value: _isAc,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: context.hg.onBrand,
                    activeTrackColor: context.hg.brand,
                    onChanged: (v) => setState(() => _isAc = v),
                  ),
                  const SizedBox(height: 10),
                  HgRoomBlueprintPreview(
                    roomNumber: _roomNumberController.text,
                    sharingCount: _sharingType,
                    monthlyRentPerBed: double.tryParse(_rentController.text.trim()) ??
                        ((_sharingConfigs.firstWhere(
                              (s) => s['sharing'] == _sharingType,
                              orElse: () => {'rent': 6500.0},
                            )['rent'] as num?)
                                ?.toDouble() ??
                            6500.0),
                    isAc: _isAc,
                    floorLabel: _floors
                        .where((f) => f['number'] == _floorNumber)
                        .map((f) => f['name'] as String)
                        .firstOrNull,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _onAddRoomPressed,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Room to Inventory'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Configured Rooms', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? AppColors.darkTextMain : AppColors.textMain)),
          const SizedBox(height: 8),
          if (_rooms.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('No rooms added yet. Use the form above to add rooms.', style: TextStyle(color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted)),
              ),
            )
          else ...[
            ...(_rooms.map((r) => r['floor_number'] as int).toSet().toList()..sort()).map((floor) {
              final floorRooms = _rooms.where((r) => r['floor_number'] == floor).toList()
                ..sort((a, b) => (a['room_number'] as String).compareTo(b['room_number'] as String));
              final floorBedCount = _beds.where((b) {
                final r = _rooms.firstWhere((room) => room['id'] == b['room_id'], orElse: () => {});
                return r['floor_number'] == floor;
              }).length;
              final isExpanded = _expandedFloors.contains(floor);

              return Card(
                color: isDark ? AppColors.darkCard : AppColors.surface,
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isExpanded ? AppColors.primary.withAlpha(90) : (isDark ? AppColors.darkBorder : AppColors.border),
                    width: isExpanded ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  children: [
                    // Floor Header (Tappable Card Header)
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedFloors.remove(floor);
                          } else {
                            _expandedFloors.add(floor);
                          }
                        });
                      },
                      borderRadius: isExpanded
                          ? const BorderRadius.vertical(top: Radius.circular(14))
                          : BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isExpanded
                              ? (isDark ? const Color(0xFF132B29) : AppColors.primaryContainer.withAlpha(120))
                              : (isDark ? AppColors.darkCard : AppColors.surface),
                          borderRadius: isExpanded
                              ? const BorderRadius.vertical(top: Radius.circular(14))
                              : BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isExpanded ? AppColors.primary : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.apartment_rounded,
                                size: 18,
                                color: isExpanded ? Colors.white : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Floor $floor',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                  ),
                                  Text(
                                    '${floorRooms.length} ${floorRooms.length == 1 ? 'Room' : 'Rooms'} • $floorBedCount Beds',
                                    style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (floorRooms.isNotEmpty && _floors.length > 1) ...[
                              IconButton(
                                icon: const Icon(Icons.copy_rounded, color: AppColors.primary, size: 18),
                                tooltip: 'Clone Floor $floor to other floors',
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(),
                                onPressed: () => _cloneFloor(floor),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isExpanded
                                    ? AppColors.primary.withAlpha(30)
                                    : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    isExpanded ? 'Hide Rooms' : 'Show Rooms',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isExpanded ? AppColors.primary : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: isExpanded ? AppColors.primary : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Collapsible Rooms List for this Floor
                    if (isExpanded) ...[
                      Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.border),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: floorRooms.map((room) {
                            final roomId = room['id'] as String;
                            final roomBeds = _beds.where((b) => b['room_id'] == roomId).toList();

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkSurface : AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              (room['room_number'] as String).contains('-')
                                                  ? 'Sub-Room ${room['room_number']}'
                                                  : 'Room ${room['room_number']}',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isDark ? const Color(0xFF382A14) : AppColors.amberContainer,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                '${room['sharing_type']}-Sharing',
                                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.amberDues),
                                              ),
                                            ),
                                            if (room['is_ac'] == 1)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isDark ? const Color(0xFF132B29) : AppColors.primaryContainer,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'AC',
                                                  style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                                            ),
                                            child: Text(
                                              '₹${(room['monthly_rent'] as num).toInt()}/mo',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 18),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            tooltip: 'Edit Room',
                                            onPressed: () => _editRoom(room),
                                          ),
                                          const SizedBox(width: 2),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.roseNotice, size: 18),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            tooltip: 'Delete Room',
                                            onPressed: () => _removeRoom(roomId),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: roomBeds.map((bed) {
                                      final isOccupied = bed['status'] == 'occupied';
                                      return Chip(
                                        avatar: Icon(
                                          Icons.single_bed_rounded,
                                          size: 16,
                                          color: isOccupied ? AppColors.roseNotice : AppColors.secondary,
                                        ),
                                        label: Text(
                                          bed['bed_label'] as String,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isOccupied ? AppColors.roseNotice : AppColors.secondary,
                                          ),
                                        ),
                                        backgroundColor: isOccupied
                                            ? (isDark ? const Color(0xFF3B1219) : AppColors.roseContainer)
                                            : (isDark ? const Color(0xFF063327) : AppColors.secondaryContainer),
                                        side: BorderSide(
                                          color: isOccupied
                                              ? (isDark ? const Color(0xFF5C1D24) : AppColors.roseNotice.withAlpha(50))
                                              : (isDark ? const Color(0xFF0F5132) : AppColors.secondary.withAlpha(50)),
                                        ),
                                        padding: const EdgeInsets.symmetric(horizontal: 4),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
          ],
        ],
      ),
    );
  }

  // STEP 3: POLICIES, SECURITY DEPOSIT & HOUSE RULES (Key-Value pairs, max 15 rules)
  Widget _buildStep3PoliciesAndRules(bool isDark) {
    final activeRulesCount = _activeRulesCount;
    final atRuleLimit = activeRulesCount >= VacatingPolicy.maxActiveRules;
    final noticeDays = _noticeDaysValue;

    return Form(
      key: _step3FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Policies & House Rules',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF28183F) : AppColors.purpleContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$activeRulesCount/${VacatingPolicy.maxActiveRules} Active',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.purpleAdvance),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Set your mandatory standard security deposit and select your hostel terms & conditions. Up to 15 rules can be active at a time; switched-off rules do not count.',
            style: TextStyle(fontSize: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          // MANDATORY FINANCIAL DEPOSIT & NOTICE POLICY CARD
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.shield_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Mandatory Security & Notice Policies',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _securityDepositController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Standard Security Deposit (₹) *',
                      hintText: 'e.g. 5000',
                      prefixText: '₹ ',
                      prefixIcon: Icon(Icons.security_outlined),
                      helperText: 'Mandatory: Baseline refundable deposit collected upon tenant admission.',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Standard security deposit is required';
                      final num = double.tryParse(v.trim());
                      if (num == null || num <= 0) return 'Enter a valid deposit amount';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile.adaptive(
                    key: const ValueKey('wizard_notice_switch'),
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.primary,
                    title: Text(
                      _noticeEnabled
                          ? '${VacatingPolicy.dayLabel(noticeDays)} Vacating Notice'
                          : 'Vacating Notice',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _noticeEnabled
                          ? 'Residents must serve a minimum notice before leaving.'
                          : 'No fixed notice period — residents can vacate any time.',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    value: _noticeEnabled,
                    onChanged: _setNoticeEnabled,
                  ),
                  if (_noticeEnabled) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      key: const ValueKey('wizard_notice_days_field'),
                      controller: _noticePeriodController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setState(_syncNoticePolicy),
                      decoration: const InputDecoration(
                        labelText: 'Vacating Notice Period (Days) *',
                        hintText: 'e.g. 10',
                        prefixIcon: Icon(Icons.timelapse_rounded),
                        suffixText: 'Days Notice',
                        helperText: 'Minimum days notice required for full deposit refund eligibility.',
                      ),
                      validator: (v) {
                        if (!_noticeEnabled) return null;
                        if (v == null || v.trim().isEmpty) return 'Enter notice days, or switch the notice period off';
                        final num = int.tryParse(v.trim());
                        if (num == null || num <= 0) return 'Must be at least 1 day';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final d in VacatingPolicy.quickPicks)
                          _buildNoticeQuickChip(
                            days: d,
                            isSelected: noticeDays == d,
                            isDark: isDark,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // HOUSE RULES SUITE CARD
          Card(
            color: isDark ? AppColors.darkCard : AppColors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.gavel_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Hostel terms & conditions',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () {
                          final allSelected = _houseRules.every((r) => VacatingPolicy.isRuleEnabled(r));
                          setState(() {
                            if (allSelected) {
                              for (final r in _houseRules) {
                                if (VacatingPolicy.isPolicyRule(r)) {
                                  _noticeEnabled = false;
                                } else {
                                  r['is_enabled'] = false;
                                }
                              }
                            } else {
                              // Activate rules one by one, never beyond the 15-active cap.
                              for (final r in _houseRules) {
                                if (VacatingPolicy.isRuleEnabled(r)) continue;
                                if (_activeRulesCount >= VacatingPolicy.maxActiveRules) break;
                                if (VacatingPolicy.isPolicyRule(r)) {
                                  _noticeEnabled = true;
                                  _syncNoticePolicy();
                                } else {
                                  r['is_enabled'] = true;
                                }
                              }
                            }
                            _syncNoticePolicy();
                          });
                        },
                        child: Text(
                          _houseRules.every((r) => VacatingPolicy.isRuleEnabled(r)) ? 'Deselect All' : 'Select All Samples',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          if (_securityDepositController.text.trim().isEmpty) {
                            _securityDepositController.text = '5000';
                          }
                          if (_noticeEnabled && _noticePeriodController.text.trim().isEmpty) {
                            _noticePeriodController.text = '15';
                            _syncNoticePolicy();
                          }
                          _goToStep(3);
                        },
                        icon: const Icon(Icons.fast_forward_rounded, size: 16, color: AppColors.primary),
                        label: const Text('Skip & Use Defaults ➔', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sample rules are shown below. Tap any rule to expand and read its terms, and select only the rules you wish to enforce.',
                    style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),

                  ..._houseRules.map((rule) {
                    final id = rule['id'] as String;
                    final key = rule['rule_key'] as String;
                    final title = rule['title'] as String;
                    final desc = rule['description'] as String;
                    final isEnabled = rule['is_enabled'] == true;
                    final isCustom = rule['is_custom'] == true;
                    final isExpanded = _expandedRules.contains(id);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isEnabled
                            ? (isDark ? AppColors.darkSurface : AppColors.surface)
                            : (isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isEnabled ? AppColors.primary : (isDark ? AppColors.darkBorder : AppColors.border),
                          width: isEnabled ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                if (isExpanded) {
                                  _expandedRules.remove(id);
                                } else {
                                  _expandedRules.add(id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: isEnabled,
                                    activeColor: AppColors.primary,
                                    onChanged: (v) => _toggleHouseRule(rule, v == true),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isEnabled
                                                ? (isDark ? AppColors.darkTextMain : AppColors.textMain)
                                                : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 2,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                                              ),
                                              child: Text(
                                                key,
                                                style: TextStyle(fontSize: 10, color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                              ),
                                            ),
                                            Text(
                                              isExpanded ? 'Hide terms' : 'Tap to read terms',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: isExpanded ? AppColors.primary : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                                fontWeight: isExpanded ? FontWeight.bold : FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                      color: isExpanded ? AppColors.primary : (isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        if (isExpanded) {
                                          _expandedRules.remove(id);
                                        } else {
                                          _expandedRules.add(id);
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (isExpanded) ...[
                            Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.border),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.darkCard : AppColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.borderLight),
                                    ),
                                    child: Text(
                                      desc,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isDark ? AppColors.darkTextMain : AppColors.textMain,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                  if (isCustom) ...[
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.roseNotice),
                                        label: const Text('Delete Rule', style: TextStyle(color: AppColors.roseNotice, fontSize: 12)),
                                        onPressed: () => _removeCustomRule(id),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),

                  // Add Custom Rule Button or 15-Rule Ceiling Warning
                  if (!atRuleLimit)
                    OutlinedButton.icon(
                      onPressed: _showAddCustomRuleDialog,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18, color: AppColors.primary),
                      label: Text('+ Add Custom House Rule ($activeRulesCount/${VacatingPolicy.maxActiveRules} active)', style: const TextStyle(fontWeight: FontWeight.bold)),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.amberContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.amberDues.withAlpha(80)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: AppColors.amberDues, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Maximum 15 active House Rules reached. Turn off a rule to add or activate another.',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMain),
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
  }

  Widget _buildNoticeQuickChip({
    required int days,
    required bool isSelected,
    required bool isDark,
  }) {
    final bg = isSelected
        ? AppColors.primary
        : (isDark ? AppColors.darkCard : AppColors.surfaceSubtle);
    final fg = isSelected
        ? Colors.white
        : (isDark ? AppColors.darkTextMain : AppColors.textMain);
    final border = isSelected
        ? AppColors.primary
        : (isDark ? AppColors.darkBorder : AppColors.border);

    return ChoiceChip(
      key: ValueKey('wizard_notice_quick_$days'),
      label: Text('$days days'),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: bg,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: fg,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        fontSize: 12,
      ),
      side: BorderSide(color: border),
      onSelected: (_) => setState(() {
        _noticePeriodController.text = days.toString();
        _syncNoticePolicy();
      }),
    );
  }

  void _showAddCustomRuleDialog() {
    // Only ACTIVE rules count towards the cap; switched-off rules don't.
    if (_activeRulesCount >= VacatingPolicy.maxActiveRules) {
      _showErrorSnackBar('Maximum 15 active House Rules reached. Turn off a rule to activate another.');
      return;
    }

    final titleController = TextEditingController();
    final keyController = TextEditingController();
    final descController = TextEditingController();
    final fineController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Add Custom House Rule', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text('$_activeRulesCount/${VacatingPolicy.maxActiveRules} active', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Rule Title *',
                    hintText: 'e.g. Quiet Study Hours',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rule title' : null,
                  onChanged: (v) {
                    keyController.text = v.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_').replaceAll(RegExp(r'[^a-z0-9_]'), '');
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: keyController,
                  decoration: const InputDecoration(
                    labelText: 'Rule Key (Slug) *',
                    hintText: 'e.g. quiet_study_hours',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter unique key' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: descController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Agreement Clause *',
                    hintText: 'e.g. You have agreed to observe silence in study room after 10 PM...',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter agreement description' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: fineController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Penalty Fine Amount (₹)',
                    hintText: 'e.g. 500 (or leave 0 for warning)',
                    prefixText: '₹ ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                    onPressed: () {
                      if (formKey.currentState?.validate() ?? false) {
                        final key = keyController.text.trim();
                        if (_houseRules.any((r) => r['rule_key'] == key)) {
                          _showErrorSnackBar('A rule with key "$key" already exists.');
                          return;
                        }
                        setState(() {
                          _houseRules.add({
                            'id': 'rule_${DateTime.now().millisecondsSinceEpoch}',
                            'rule_key': key,
                            'title': titleController.text.trim(),
                            'description': descController.text.trim(),
                            'fine_amount': double.tryParse(fineController.text.trim()) ?? 0.0,
                            'action_type': 'fine',
                            'is_enabled': true,
                            'is_custom': true,
                          });
                        });
                        Navigator.pop(ctx);
                        _showSuccessSnackBar('Added custom rule: ${titleController.text.trim()}');
                      }
                    },
                    child: const Text('Add Rule to Policy'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _removeCustomRule(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Custom Rule?'),
        content: const Text('Are you sure you want to remove this custom rule from your hostel policy?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() {
        _houseRules.removeWhere((r) => r['id'] == id);
      });
      _showSuccessSnackBar('Removed custom house rule.');
    }
  }

  // STEP 4: BLUEPRINT CONFIRMATION & CROSS-CHECK
  Widget _buildStep4ConfirmationReview(bool isDark) {
    final totalBeds = _beds.length;
    final totalRooms = _rooms.length;
    final totalFloors = _floors.length;
    final activeRules = _houseRules.where((r) => r['is_enabled'] == true).toList();
    final deposit = _securityDepositController.text.trim().isNotEmpty
        ? _securityDepositController.text.trim()
        : '5000';
    final noticeDays = _noticeDaysValue;

    double potentialGrossRevenue = 0.0;
    for (final r in _rooms) {
      final monthlyRent = (r['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      final sharing = (r['sharing_type'] as num?)?.toInt() ?? 1;
      potentialGrossRevenue += (monthlyRent * sharing);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Property Blueprint & Confirmation',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
        ),
        const SizedBox(height: 6),
        Text(
          'Please cross-check your building inventory, active sharing tiers, and property policies before launching the live dashboard.',
          style: TextStyle(fontSize: 14, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(height: 16),

        // CARD 1: EXECUTIVE BLUEPRINT KPI CARD
        Card(
          color: isDark ? AppColors.darkCard : AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.apartment_rounded, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : 'Sunrise Luxury PG',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                          ),
                          Text(
                            'Phone: +91 ${_phoneController.text.trim().isNotEmpty ? _phoneController.text.trim() : "9876543210"} • UPI: ${_upiController.text.trim().isNotEmpty ? _upiController.text.trim() : "Not Set"}',
                            style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                          ),
                          if (_locationController.text.trim().isNotEmpty || _cityController.text.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Location: ${_locationController.text.trim()}, ${_cityController.text.trim()}${_stateController.text.trim().isNotEmpty ? ", ${_stateController.text.trim()}" : ""}${_pincodeController.text.trim().isNotEmpty ? " - ${_pincodeController.text.trim()}" : ""}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                          if (_addressController.text.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Address: ${_addressController.text.trim()}',
                              style: TextStyle(fontSize: 10, color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: isDark ? AppColors.darkBorder : AppColors.border, height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildBlueprintMetric(
                        label: 'Total Floors',
                        value: '$totalFloors',
                        caption: 'Building Levels',
                        icon: Icons.layers_rounded,
                        color: AppColors.primary,
                        isDark: isDark,
                      ),
                    ),
                    Expanded(
                      child: _buildBlueprintMetric(
                        label: 'Total Rooms',
                        value: '$totalRooms',
                        caption: 'Configured',
                        icon: Icons.meeting_room_rounded,
                        color: AppColors.secondary,
                        isDark: isDark,
                      ),
                    ),
                    Expanded(
                      child: _buildBlueprintMetric(
                        label: 'Total Beds',
                        value: '$totalBeds',
                        caption: 'Max Capacity',
                        icon: Icons.bed_rounded,
                        color: AppColors.purpleAdvance,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF132B29) : AppColors.secondaryContainer.withAlpha(80),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.trending_up_rounded, color: AppColors.secondary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Estimated 100% Occupancy Potential Gross Revenue: ₹${potentialGrossRevenue.toInt()}/mo',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.secondary),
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

        // CARD 2: FLOOR-BY-FLOOR INVENTORY CROSS-CHECK
        Card(
          color: isDark ? AppColors.darkCard : AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Floor-by-Floor Inventory Cross-Check',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...(_floors..sort((a, b) => (a['number'] as int).compareTo(b['number'] as int))).map((fl) {
                  final floorNum = fl['number'] as int;
                  final floorName = fl['name'] as String;
                  final floorRooms = _rooms.where((r) => r['floor_number'] == floorNum).toList()
                    ..sort((a, b) => (a['room_number'] as String).compareTo(b['room_number'] as String));
                  final floorBedsCount = _beds.where((b) {
                    final r = _rooms.firstWhere((room) => room['id'] == b['room_id'], orElse: () => {});
                    return r['floor_number'] == floorNum;
                  }).length;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              floorName,
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                            ),
                            Text(
                              '${floorRooms.length} Rooms • $floorBedsCount Beds',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (floorRooms.isEmpty)
                          Text('No rooms added on this floor', style: TextStyle(fontSize: 11, color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted))
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: floorRooms.map((r) {
                              final roomNo = r['room_number'] as String;
                              final sharing = r['sharing_type'] as int;
                              final rent = (r['monthly_rent'] as num).toInt();
                              final isAc = r['is_ac'] == true || r['is_ac'] == 1;

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                                ),
                                child: Text(
                                  'Room $roomNo ($sharing-Share${isAc ? " • AC" : ""} • ₹$rent)',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // CARD 3: POLICIES & ACTIVE RULES SUMMARY
        Card(
          color: isDark ? AppColors.darkCard : AppColors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.policy_outlined, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Operational Policies & Rules Summary',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildPolicySummaryBadge(
                      label: 'Security Deposit',
                      value: '₹$deposit',
                      icon: Icons.security_rounded,
                      color: AppColors.primary,
                      isDark: isDark,
                    ),
                    _buildPolicySummaryBadge(
                      label: 'Notice Period',
                      value: noticeDays > 0 ? '$noticeDays Days' : 'No notice period',
                      icon: Icons.timelapse_rounded,
                      color: AppColors.secondary,
                      isDark: isDark,
                    ),
                    _buildPolicySummaryBadge(
                      label: 'Reminder Horizon',
                      value: '$_reminderWindowDays Days Prior',
                      icon: Icons.notifications_active_rounded,
                      color: AppColors.amberDues,
                      isDark: isDark,
                    ),
                    _buildPolicySummaryBadge(
                      label: 'Grace Period',
                      value: '$_graceDays Days Grace',
                      icon: Icons.event_available_rounded,
                      color: AppColors.primary,
                      isDark: isDark,
                    ),
                    _buildPolicySummaryBadge(
                      label: 'Late Fine',
                      value: '₹${_dailyLateFine.toInt()} / Day',
                      icon: Icons.payments_outlined,
                      color: AppColors.roseNotice,
                      isDark: isDark,
                    ),
                    _buildPolicySummaryBadge(
                      label: 'Enforced Rules',
                      value: '${activeRules.length} Active Rules',
                      icon: Icons.gavel_rounded,
                      color: AppColors.purpleAdvance,
                      isDark: isDark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildBlueprintMetric({
    required String label,
    required String value,
    required String caption,
    required IconData icon,
    required Color color,
    bool isDark = false,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain)),
        Text(caption, style: TextStyle(fontSize: 10, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildPolicySummaryBadge({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    bool isDark = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 9, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary)),
              Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkTextMain : AppColors.textMain)),
            ],
          ),
        ],
      ),
    );
  }

  // BOTTOM NAVIGATION ACTIONS
  Widget _buildBottomNavigationActions(bool isDark) {
    final hg = context.hg;
    return Container(
      decoration: BoxDecoration(
        color: hg.surface,
        border: Border(top: BorderSide(color: hg.border, width: 1)),
        boxShadow: hg.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Row(
        children: [
          if (_currentStep > 0) ...[
            OutlinedButton(
              onPressed: () => _goToStep(_currentStep - 1),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(96, 50),
                side: BorderSide(color: hg.borderStrong),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                'Back',
                style: TextStyle(color: hg.ink, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: _currentStep < 3
                ? ElevatedButton(
                    key: const ValueKey('setup_wizard_next_btn'),
                    onPressed: () {
                      if (_currentStep == 0) {
                        if (_step1FormKey.currentState?.validate() ?? false) {
                          _goToStep(1);
                        } else {
                          scrollToFirstFormError(_step1FormKey.currentContext);
                        }
                      } else if (_currentStep == 1) {
                        if (_floors.isEmpty) {
                          _showErrorSnackBar('Please add at least 1 floor!');
                          return;
                        }
                        if (!_sharingConfigs.any((s) => s['enabled'] == true)) {
                          _showErrorSnackBar('Please enable at least 1 sharing model!');
                          return;
                        }
                        if (_rooms.isEmpty) {
                          _showErrorSnackBar('Add at least 1 room before continuing.');
                          return;
                        }
                        _goToStep(2);
                      } else if (_currentStep == 2) {
                        if (!(_step3FormKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        _goToStep(3);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(64, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      _currentStep == 0
                          ? 'Next: Rooms & Beds →'
                          : (_currentStep == 1
                              ? 'Next: Policies & Rules →'
                              : 'Next: Review & Confirm →'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  )
                : ElevatedButton.icon(
                    key: const ValueKey('setup_wizard_confirm_btn'),
                    onPressed: _completeSetup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(64, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
                    label: const Text(
                      'Confirm & Launch HostelGrid 🚀',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
