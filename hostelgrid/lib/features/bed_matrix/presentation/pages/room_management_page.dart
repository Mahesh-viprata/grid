import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_building_tower.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_room_blueprint_preview.dart';

class RoomManagementPage extends StatefulWidget {
  const RoomManagementPage({super.key});

  @override
  State<RoomManagementPage> createState() => _RoomManagementPageState();
}

class _RoomManagementPageState extends State<RoomManagementPage> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();

  bool _isLoading = true;
  bool _isSaving = false;

  // CARD 1: Building Floors State (Exact Onboarding Parity)
  final List<Map<String, dynamic>> _floors = [];
  final Set<int> _expandedFloors = {};
  bool _isFloorsLocked = false;
  final TextEditingController _totalFloorsController = TextEditingController();
  bool _includeGroundFloor = false;

  // CARD 2: Sharing Types & Rents State (1..10 Ceiling with Dynamic Addition)
  final List<Map<String, dynamic>> _sharingConfigs = [
    {'sharing': 1, 'label': '1-Share (Single)', 'enabled': true, 'rent': 9000.0, 'controller': TextEditingController(), 'is_custom': false},
    {'sharing': 2, 'label': '2-Share (Double)', 'enabled': true, 'rent': 6500.0, 'controller': TextEditingController(), 'is_custom': false},
    {'sharing': 3, 'label': '3-Share (Triple)', 'enabled': true, 'rent': 5500.0, 'controller': TextEditingController(), 'is_custom': false},
    {'sharing': 4, 'label': '4-Share (Quad)', 'enabled': false, 'rent': 4500.0, 'controller': TextEditingController(), 'is_custom': false},
    {'sharing': 5, 'label': '5-Share (Dorm)', 'enabled': false, 'rent': 4000.0, 'controller': TextEditingController(), 'is_custom': false},
  ];

  // CARD 3: Add New Room Form State (Exact Onboarding Content Parity)
  int _floorNumber = 1;
  final TextEditingController _roomNumberController = TextEditingController();
  int _sharingType = 2;
  final TextEditingController _rentController = TextEditingController();
  bool _isAc = false;

  // CARD 4: Configured Building Inventory
  final List<Map<String, dynamic>> _rooms = [];
  final List<Map<String, dynamic>> _beds = [];
  final Set<String> _occupiedBedIds = {};

  @override
  void initState() {
    super.initState();
    _loadExistingInventory();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _totalFloorsController.dispose();
    _roomNumberController.dispose();
    _rentController.dispose();
    for (final s in _sharingConfigs) {
      (s['controller'] as TextEditingController?)?.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExistingInventory() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final dbRooms = await db.getRooms();
      final dbBeds = await db.getBeds();

      final occupied = <String>{};
      for (final b in dbBeds) {
        final status = (b['status'] as String? ?? '').toLowerCase();
        if (status == 'occupied' || b['resident_id'] != null) {
          occupied.add(b['id'] as String);
        }
      }

      // Convert DB rooms
      final rooms = <Map<String, dynamic>>[];
      for (final r in dbRooms) {
        rooms.add({
          'id': r['id'] as String,
          'floor_number': (r['floor_number'] as num).toInt(),
          'room_number': r['room_number'] as String,
          'sharing_type': (r['sharing_type'] as num).toInt(),
          'monthly_rent': (r['monthly_rent'] as num).toDouble(),
          'is_ac': (r['is_ac'] == 1 || r['is_ac'] == true),
        });
      }

      // Convert DB beds
      final beds = <Map<String, dynamic>>[];
      for (final b in dbBeds) {
        beds.add({
          'id': b['id'] as String,
          'room_id': b['room_id'] as String,
          'bed_label': b['bed_label'] as String,
          'status': b['status'] as String? ?? 'available',
          'resident_id': b['resident_id'],
        });
      }

      // Determine Floors
      final floorNums = rooms.map((r) => r['floor_number'] as int).toSet().toList()..sort();
      final floors = <Map<String, dynamic>>[];
      if (floorNums.isEmpty) {
        floors.add({'number': 1, 'name': 'Floor 1'});
        floors.add({'number': 2, 'name': 'Floor 2'});
      } else {
        for (final fn in floorNums) {
          floors.add({
            'number': fn,
            'name': fn == 0 ? 'Ground Floor' : 'Floor $fn',
          });
        }
      }

      // Load saved sharing configs if any
      final savedConfigs = await db.getSharingConfigs();
      if (savedConfigs.isNotEmpty) {
        _sharingConfigs.clear();
        for (final sc in savedConfigs) {
          final rentVal = (sc['rent'] as num).toDouble();
          _sharingConfigs.add({
            'sharing': sc['sharing'] as int,
            'label': sc['label'] as String,
            'enabled': (sc['enabled'] == 1 || sc['enabled'] == true),
            'rent': rentVal,
            'controller': TextEditingController(text: rentVal.toInt().toString()),
            'is_custom': (sc['is_custom'] == 1 || sc['is_custom'] == true),
          });
        }
      }

      // Check max sharing in rooms to auto-expand sharing configs if > 5
      for (final r in rooms) {
        final sh = r['sharing_type'] as int;
        if (!_sharingConfigs.any((s) => s['sharing'] == sh)) {
          final defaultRent = (r['monthly_rent'] as num).toDouble();
          _sharingConfigs.add({
            'sharing': sh,
            'label': '$sh-Share ($sh Beds)',
            'enabled': true,
            'rent': defaultRent,
            'controller': TextEditingController(text: defaultRent.toInt().toString()),
            'is_custom': true,
          });
        }
      }
      _sharingConfigs.sort((a, b) => (a['sharing'] as int).compareTo(b['sharing'] as int));

      final initialFloor = floors.isNotEmpty ? floors.first['number'] as int : 1;

      if (mounted) {
        setState(() {
          _rooms.clear();
          _rooms.addAll(rooms);
          _beds.clear();
          _beds.addAll(beds);
          _occupiedBedIds.clear();
          _occupiedBedIds.addAll(occupied);
          _floors.clear();
          _floors.addAll(floors);
          _expandedFloors.addAll(floors.map((f) => f['number'] as int));
          _floorNumber = initialFloor;
          _isFloorsLocked = floors.isNotEmpty;
          _totalFloorsController.text = '${floors.where((f) => f['number'] != 0).length}';
          _includeGroundFloor = floors.any((f) => f['number'] == 0);
          _isLoading = false;
        });

        _roomNumberController.text = _suggestNextRoomNumber(initialFloor);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _suggestNextRoomNumber(int floorNumber) {
    final floorRooms = _rooms.where((r) => r['floor_number'] == floorNumber).toList();
    if (floorRooms.isEmpty) {
      if (floorNumber == 0) return 'G01';
      return '${floorNumber}01';
    }

    final nums = <int>[];
    for (final r in floorRooms) {
      final rm = r['room_number'] as String;
      final parsed = int.tryParse(rm.replaceAll(RegExp(r'[^0-9]'), ''));
      if (parsed != null) nums.add(parsed);
    }

    if (nums.isNotEmpty) {
      nums.sort();
      final next = nums.last + 1;
      return floorNumber == 0 ? 'G${next.toString().padLeft(2, '0')}' : '$next';
    } else {
      return '${floorNumber}0${floorRooms.length + 1}';
    }
  }

  void _generateFloorsCount(int count) {
    if (count <= 0 || count > 50) {
      _showErrorSnackBar('Enter a valid floor count between 1 and 50.');
      return;
    }

    final newFloors = <Map<String, dynamic>>[];
    if (_includeGroundFloor) {
      newFloors.add({'number': 0, 'name': 'Ground Floor'});
    }
    for (int i = 1; i <= count; i++) {
      newFloors.add({'number': i, 'name': 'Floor $i'});
    }

    newFloors.sort((a, b) => (a['number'] as int).compareTo(b['number'] as int));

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

    setState(() {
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

  void _onToggleGroundFloor(bool include) {
    if (_isFloorsLocked) return;

    if (include) {
      if (!_floors.any((f) => f['number'] == 0)) {
        setState(() {
          _includeGroundFloor = true;
          _floors.insert(0, {'number': 0, 'name': 'Ground Floor'});
          _expandedFloors.add(0);
          _floors.sort((a, b) => (a['number'] as int).compareTo(b['number'] as int));
        });
        _showSuccessSnackBar('Ground Floor added to building.');
      } else {
        setState(() => _includeGroundFloor = true);
      }
    } else {
      final groundRooms = _rooms.where((r) => r['floor_number'] == 0).toList();
      if (groundRooms.isNotEmpty) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
                SizedBox(width: 8),
                Expanded(child: Text('Ground Floor Has Rooms')),
              ],
            ),
            content: Text(
              'Ground Floor has ${groundRooms.length} configured room(s). Removing it will delete these rooms. Are you sure?',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice),
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _includeGroundFloor = false;
                    _forceDeleteFloorAndRooms(0);
                  });
                },
                child: const Text('Remove Ground Floor'),
              ),
            ],
          ),
        );
      } else {
        setState(() {
          _includeGroundFloor = false;
          _floors.removeWhere((f) => f['number'] == 0);
          _expandedFloors.remove(0);
          if (_floorNumber == 0 && _floors.isNotEmpty) {
            _floorNumber = _floors.first['number'] as int;
          }
        });
        _showSuccessSnackBar('Ground Floor removed.');
      }
    }
  }

  void _removeConfiguredFloor(int floorNum) {
    final floorRooms = _rooms.where((r) => r['floor_number'] == floorNum).toList();
    if (floorRooms.isNotEmpty) {
      final floorBeds = _beds.where((b) => floorRooms.any((r) => r['id'] == b['room_id'])).toList();
      final hasActiveBeds = floorBeds.any((b) {
        final s = (b['status'] as String? ?? '').toLowerCase();
        return s == 'occupied' ||
            s == 'vacating' ||
            s == 'hold' ||
            s == 'advance hold' ||
            s == 'reserved' ||
            _occupiedBedIds.contains(b['id']);
      });
      if (hasActiveBeds) {
        _showErrorSnackBar('Cannot delete a floor that has occupied, vacating, or held beds.');
        return;
      }
      final floorObj = _floors.firstWhere((f) => f['number'] == floorNum, orElse: () => {'name': 'Floor $floorNum'});
      final floorName = floorObj['name'] as String;
      final bedCount = floorBeds.length;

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
      final defaultRent = nextSharing >= 6 ? 3500.0 : 4000.0;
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

  void _removeSharingType(int sharingNum) {
    final sharingRooms = _rooms.where((r) => r['sharing_type'] == sharingNum).toList();
    if (sharingRooms.isNotEmpty) {
      _showErrorSnackBar('Cannot remove $sharingNum-sharing because ${sharingRooms.length} room(s) are currently configured with it.');
      return;
    }
    setState(() {
      _sharingConfigs.removeWhere((c) => c['sharing'] == sharingNum);
      if (_sharingType == sharingNum && _sharingConfigs.isNotEmpty) {
        _sharingType = _sharingConfigs.first['sharing'] as int;
      }
    });
    _showSuccessSnackBar('Removed $sharingNum-sharing option.');
  }

  void _onToggleSharingConfig(Map<String, dynamic> cfg, bool isEnabled) {
    final sharingNum = cfg['sharing'] as int;
    final sharingRooms = _rooms.where((r) => r['sharing_type'] == sharingNum).toList();

    if (!isEnabled && sharingRooms.isNotEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.roseNotice, size: 24),
              SizedBox(width: 8),
              Expanded(child: Text('Sharing Has Configured Rooms')),
            ],
          ),
          content: Text(
            '${cfg['label']} is currently used by ${sharingRooms.length} room(s). '
            'Disabling it will prevent adding new rooms with this sharing model.',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Keep Enabled'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.roseNotice,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                setState(() => cfg['enabled'] = false);
                Navigator.pop(ctx);
              },
              child: const Text('Disable Sharing'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => cfg['enabled'] = isEnabled);
  }

  void _onAddRoomPressed() {
    final roomNum = _roomNumberController.text.trim();
    if (roomNum.isEmpty) {
      _showErrorSnackBar('Enter a valid room number!');
      return;
    }

    final defaultRent = (_sharingConfigs.firstWhere((s) => s['sharing'] == _sharingType, orElse: () => {})['rent'] as num?)?.toDouble() ?? 6500.0;
    final rent = double.tryParse(_rentController.text.trim()) ?? defaultRent;
    final roomId = 'room_${_floorNumber}_$roomNum';

    if (_rooms.any((r) => r['id'] == roomId)) {
      _showErrorSnackBar('Room $roomNum already exists on Floor $_floorNumber!');
      return;
    }

    setState(() {
      _addRoomInternal(
        floor: _floorNumber,
        roomNumber: roomNum,
        sharing: _sharingType,
        rent: rent,
        isAc: _isAc,
      );
      _roomNumberController.text = _suggestNextRoomNumber(_floorNumber);
    });

    _showSuccessSnackBar('Room $roomNum added with $_sharingType beds!');
  }

  void _addRoomInternal({
    required int floor,
    required String roomNumber,
    required int sharing,
    required double rent,
    required bool isAc,
  }) {
    final roomId = 'room_${floor}_$roomNumber';
    _rooms.add({
      'id': roomId,
      'floor_number': floor,
      'room_number': roomNumber,
      'sharing_type': sharing,
      'monthly_rent': rent,
      'is_ac': isAc,
    });

    final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
    for (int i = 0; i < sharing; i++) {
      final label = '$roomNumber-${letters[i]}';
      final bedId = 'bed_${floor}_${roomNumber}_${letters[i].toLowerCase()}';
      _beds.add({
        'id': bedId,
        'room_id': roomId,
        'bed_label': label,
        'status': 'available',
        'resident_id': null,
      });
    }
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
      _showErrorSnackBar('No other floors configured. Add more floors above first!');
      return;
    }

    final selectedTargetFloors = otherFloors.map((fl) => fl['number'] as int).toSet();
    final srcBedsCount = srcRooms.fold<int>(
      0,
      (sum, r) => sum + ((r['sharing_type'] as int?) ?? 2),
    );

    showHgModalSheet<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final hg = modalCtx.hg;
            final totalNewBeds = selectedTargetFloors.length * srcBedsCount;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      HgDuotoneBadge(
                        icon: HgIcons.buildingsDuotone,
                        color: hg.brand,
                        background: hg.brandSoft,
                        size: 40,
                        iconSize: 20,
                        radius: 12,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Clone Floor $srcFloor Template',
                          style: AppTheme.display(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: hg.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(HgIcons.close, size: 20, color: hg.inkSecondary),
                        onPressed: () => Navigator.pop(modalCtx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Replicate ${srcRooms.length} rooms ($srcBedsCount beds) from Floor $srcFloor to selected floors with automatic room renumbering.',
                    style: TextStyle(fontSize: 12.5, color: hg.inkSecondary),
                  ),
                  const SizedBox(height: 12),
                  // Visual Blueprint Ripple Preview Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: hg.brandSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: hg.brand.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Floor $srcFloor',
                              style: AppTheme.display(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: hg.brand,
                              ),
                            ),
                            Text(
                              '${srcRooms.length}R · $srcBedsCount beds',
                              style: TextStyle(fontSize: 11, color: hg.inkSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Icon(HgIcons.arrowRight, size: 16, color: hg.brand),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${selectedTargetFloors.length} target ${selectedTargetFloors.length == 1 ? 'floor' : 'floors'}',
                                style: AppTheme.display(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                              ),
                              Text(
                                '+${selectedTargetFloors.length * srcRooms.length} rooms · +$totalNewBeds beds',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: hg.vacant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Target Floors:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hg.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: otherFloors.map((fl) {
                      final fn = fl['number'] as int;
                      final isSel = selectedTargetFloors.contains(fn);
                      return FilterChip(
                        label: Text(fl['name'] as String),
                        selected: isSel,
                        selectedColor: hg.brand,
                        backgroundColor: hg.surfaceTonal,
                        checkmarkColor: hg.onBrand,
                        side: BorderSide(color: isSel ? hg.brand : hg.border),
                        labelStyle: TextStyle(
                          color: isSel ? hg.onBrand : hg.ink,
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12,
                        ),
                        onSelected: (val) {
                          setModalState(() {
                            if (val) {
                              selectedTargetFloors.add(fn);
                            } else {
                              selectedTargetFloors.remove(fn);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hg.brand,
                        foregroundColor: hg.onBrand,
                      ),
                      icon: const Icon(Icons.bolt_rounded),
                      label: Text('Clone to ${selectedTargetFloors.length} Floors Now'),
                      onPressed: selectedTargetFloors.isEmpty
                          ? null
                          : () {
                              int totalCloned = 0;
                              setState(() {
                                for (final targetFl in selectedTargetFloors) {
                                  for (final srcR in srcRooms) {
                                    final origNum = srcR['room_number'] as String;
                                    String newRoomNum;
                                    final match = RegExp(r'^(\d+)(.*)$').firstMatch(origNum);
                                    if (match != null) {
                                      final suffix = match.group(2) ?? '';
                                      final digits = match.group(1)!;
                                      final lastDigits = digits.length > 1 ? digits.substring(1) : digits;
                                      newRoomNum = targetFl == 0 ? 'G$lastDigits$suffix' : '$targetFl$lastDigits$suffix';
                                    } else {
                                      newRoomNum = '${targetFl}_$origNum';
                                    }

                                    final newRoomId = 'room_${targetFl}_$newRoomNum';
                                    final existingIdx = _rooms.indexWhere((r) => r['id'] == newRoomId);
                                    final isAcVal = srcR['is_ac'] == true || srcR['is_ac'] == 1;

                                    if (existingIdx != -1) {
                                      _rooms[existingIdx]['is_ac'] = isAcVal;
                                      _rooms[existingIdx]['monthly_rent'] = (srcR['monthly_rent'] as num).toDouble();
                                      _rooms[existingIdx]['sharing_type'] = srcR['sharing_type'] as int;
                                      totalCloned++;
                                    } else {
                                      _addRoomInternal(
                                        floor: targetFl,
                                        roomNumber: newRoomNum,
                                        sharing: srcR['sharing_type'] as int,
                                        rent: (srcR['monthly_rent'] as num).toDouble(),
                                        isAc: isAcVal,
                                      );
                                      totalCloned++;
                                    }
                                  }
                                }
                              });
                              Navigator.pop(modalCtx);
                              _showSuccessSnackBar('Cloned $totalCloned rooms across ${selectedTargetFloors.length} floors.');
                            },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _editRoom(String roomId) {
    final room = _rooms.firstWhere((r) => r['id'] == roomId);
    final roomNumController = TextEditingController(text: room['room_number']);
    final rentController = TextEditingController(text: (room['monthly_rent'] as num).toStringAsFixed(0));
    int sharing = room['sharing_type'] as int;
    bool isAc = room['is_ac'] as bool;
    final editFormKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.edit_outlined, color: AppColors.primary, size: 22),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Edit Room ${room['room_number']}')),
                ],
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: editFormKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: roomNumController,
                        decoration: const InputDecoration(labelText: 'Room Number *'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter room number' : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: sharing,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Sharing Model *'),
                        items: List.generate(10, (i) => i + 1)
                            .map((s) => DropdownMenuItem(value: s, child: Text('$s-Share')))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDlgState(() {
                              sharing = val;
                              final cfg = _sharingConfigs.firstWhere((c) => c['sharing'] == val, orElse: () => <String, dynamic>{});
                              if (cfg.isNotEmpty) {
                                rentController.text = (cfg['rent'] as num).toStringAsFixed(0);
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: rentController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Monthly Rent (₹) *', prefixText: '₹'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rent' : null,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: const Text('Air Conditioned (AC)', style: TextStyle(fontSize: 13)),
                        value: isAc,
                        activeThumbColor: AppColors.secondary,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => setDlgState(() => isAc = val),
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
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                  onPressed: () {
                    if (editFormKey.currentState?.validate() ?? false) {
                      final newNum = roomNumController.text.trim();
                      final newRent = double.tryParse(rentController.text.trim()) ?? (room['monthly_rent'] as num).toDouble();
                      setState(() {
                        room['room_number'] = newNum;
                        room['sharing_type'] = sharing;
                        room['monthly_rent'] = newRent;
                        room['is_ac'] = isAc;

                        final roomBeds = _beds.where((b) => b['room_id'] == roomId).toList();
                        final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
                        if (sharing > roomBeds.length) {
                          final floor = room['floor_number'] as int;
                          for (int i = roomBeds.length; i < sharing; i++) {
                            final label = '$newNum-${letters[i]}';
                            final bedId = 'bed_${floor}_${newNum}_${letters[i].toLowerCase()}';
                            _beds.add({
                              'id': bedId,
                              'room_id': roomId,
                              'bed_label': label,
                              'status': 'available',
                              'resident_id': null,
                            });
                          }
                        } else if (sharing < roomBeds.length) {
                          final toRemove = roomBeds.reversed.where((b) => b['status'] != 'occupied').take(roomBeds.length - sharing).toList();
                          for (final rb in toRemove) {
                            _beds.removeWhere((b) => b['id'] == rb['id']);
                          }
                        }
                      });
                      Navigator.pop(dlgCtx);
                      _showSuccessSnackBar('Room $newNum updated!');
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _removeRoom(String roomId) {
    final roomBeds = _beds.where((b) => b['room_id'] == roomId).toList();
    final hasOccupied = roomBeds.any((b) => b['status'] == 'occupied' || _occupiedBedIds.contains(b['id']));

    if (hasOccupied) {
      _showErrorSnackBar('Cannot delete room with occupied beds! Vacate or transfer residents first.');
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Room?'),
        content: const Text('Are you sure you want to remove this room and its beds?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roseNotice, foregroundColor: Colors.white),
            onPressed: () {
              setState(() {
                _rooms.removeWhere((r) => r['id'] == roomId);
                _beds.removeWhere((b) => b['room_id'] == roomId);
              });
              Navigator.pop(ctx);
              _showSuccessSnackBar('Room deleted.');
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAndReturn() async {
    if (_rooms.isEmpty) {
      _showErrorSnackBar('Add at least one room before saving!');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final db = sl<DatabaseService>();
      await db.syncRoomsAndBeds(rooms: _rooms, beds: _beds);

      // Persist sharing types, checkbox enabled states, and customized base rents
      final configsToSave = _sharingConfigs.map((cfg) {
        final ctrl = cfg['controller'];
        final rentFromCtrl = (ctrl is TextEditingController)
            ? (double.tryParse(ctrl.text.trim()) ?? (cfg['rent'] as num).toDouble())
            : (cfg['rent'] as num).toDouble();
        return {
          'sharing': cfg['sharing'] as int,
          'label': cfg['label'] as String,
          'enabled': cfg['enabled'] == true ? 1 : 0,
          'rent': rentFromCtrl,
          'is_custom': cfg['is_custom'] == true ? 1 : 0,
        };
      }).toList();

      await db.saveSharingConfigs(configsToSave);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${_rooms.length} rooms and ${_beds.length} beds synced to Bed Matrix!'),
            backgroundColor: AppColors.secondary,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showErrorSnackBar('Error saving inventory: $e');
      }
    }
  }

  void _showSuccessSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.secondary, behavior: SnackBarBehavior.floating),
    );
  }

  void _showErrorSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.roseNotice, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSharingsCount = _sharingConfigs.where((s) => s['enabled'] == true).length;

    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        backgroundColor: hg.canvas,
        title: const Text('Manage Floors & Rooms'),
      ),
      bottomNavigationBar: _isLoading
          ? null
          : Container(
              decoration: BoxDecoration(
                color: hg.surface,
                border: Border(top: BorderSide(color: hg.border)),
                boxShadow: hg.cardShadow,
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_rooms.length} Rooms · ${_beds.length} Beds',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: hg.ink,
                              ),
                            ),
                            Text(
                              'Ready to sync to Bed Matrix',
                              style: TextStyle(
                                fontSize: 11,
                                color: hg.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveAndReturn,
                          icon: _isSaving
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: hg.onBrand,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 18),
                          label: const Text(
                            'Save & Sync',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Configure your floors, sharing types, and rooms. Clone floor layouts to populate multiple floors in seconds.',
                      style: TextStyle(fontSize: 13, color: hg.inkSecondary),
                    ),
                    const SizedBox(height: 16),

                    // CARD 1: BUILDING FLOORS MANAGEMENT
                    _buildFloorsCard(),
                    const SizedBox(height: 16),

                    // CARD 2: SHARING TYPES & PRICING (WITH DYNAMIC HIGHER SHARING UP TO 10)
                    _buildSharingTypesCard(activeSharingsCount),
                    const SizedBox(height: 16),

                    // CARD 3: ADD NEW ROOM (EXACT ONBOARDING LOOK & FEEL)
                    _buildAddNewRoomCard(),
                    const SizedBox(height: 20),

                    // CARD 4: CONFIGURED BUILDING INVENTORY
                    _buildConfiguredInventoryCard(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  // CARD 1: BUILDING FLOORS MANAGEMENT (Exact Onboarding Parity)
  Widget _buildFloorsCard() {
    final hg = context.hg;
    return Card(
      elevation: 0,
      color: hg.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: hg.border),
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
                    color: hg.brandSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.apartment_rounded, color: hg.brand, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Building Floors',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: hg.brandSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${_floors.length} Floors',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.brand),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Single unified Quick Setup by Floor Count (1-tap generator)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: hg.surfaceTonal,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: hg.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.flash_on_rounded, size: 16, color: hg.brand),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Set Building Floors',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: hg.ink),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Enter total floors count to generate all floors in one tap (e.g. 5 creates Floors 1 to 5).',
                    style: TextStyle(fontSize: 11, color: hg.inkSecondary),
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
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Number of Floors',
                                      hintText: 'e.g. 5',
                                      prefixIcon: Icon(Icons.apartment_rounded, color: hg.brand, size: 20),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    ),
                                  ),
                                ),
                                if (_isFloorsLocked) ...[
                                  const SizedBox(width: 8),
                                  IconButton(
                                    key: const Key('edit_floors_button'),
                                    icon: Icon(Icons.edit_rounded, color: hg.brand, size: 22),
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
                                  backgroundColor: hg.brand,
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
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Number of Floors',
                                hintText: 'e.g. 5',
                                prefixIcon: Icon(Icons.apartment_rounded, color: hg.brand, size: 20),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (_isFloorsLocked)
                            OutlinedButton.icon(
                              key: const Key('edit_floors_button'),
                              onPressed: () => setState(() => _isFloorsLocked = false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: hg.brand,
                                side: BorderSide(color: hg.brand),
                                minimumSize: const Size(0, 48),
                              ),
                              icon: Icon(Icons.edit_rounded, size: 18, color: hg.brand),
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
                                backgroundColor: hg.brand,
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
                    onTap: _isFloorsLocked ? null : () => _onToggleGroundFloor(!_includeGroundFloor),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _includeGroundFloor,
                          activeColor: hg.brand,
                          onChanged: _isFloorsLocked ? null : (v) => _onToggleGroundFloor(v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            'Include Ground Floor (G, 1, 2...)',
                            style: TextStyle(
                              fontSize: 12,
                              color: _isFloorsLocked ? hg.inkMuted : hg.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Creative Live Animated Building Stack Tower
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
    );
  }

  // CARD 2: SHARING TYPES & RENTS (Exact Onboarding Parity + Dynamic Higher Sharing up to 10)
  Widget _buildSharingTypesCard(int activeSharingsCount) {
    final hg = context.hg;
    return Card(
      elevation: 0,
      color: hg.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: hg.border),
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
                    color: hg.vacatingSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.people_outline_rounded, color: hg.vacating, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Sharing Types & Rents',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: hg.vacantSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$activeSharingsCount Active',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.vacant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Enable the sharing models your hostel operates. Default base rent will pre-fill when adding rooms.',
              style: TextStyle(fontSize: 12, color: hg.inkSecondary),
            ),
            const SizedBox(height: 14),

            ..._sharingConfigs.map((cfg) {
              final isEnabled = cfg['enabled'] as bool;
              final sharingNum = cfg['sharing'] as int;
              final label = cfg['label'] as String;
              final controller = cfg['controller'] as TextEditingController;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isEnabled ? hg.surface : hg.surfaceTonal,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isEnabled ? hg.brand.withAlpha(110) : hg.border,
                    width: isEnabled ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: isEnabled,
                      activeColor: hg.brand,
                      onChanged: (v) => _onToggleSharingConfig(cfg, v ?? false),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: isEnabled ? hg.ink : hg.inkMuted,
                            ),
                          ),
                          Text(
                            '$sharingNum beds per room',
                            style: TextStyle(fontSize: 11, color: hg.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: TextFormField(
                        controller: controller,
                        enabled: isEnabled,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Base Rent',
                          hintText: 'e.g. ${(cfg['rent'] as num).toInt()}',
                          prefixText: '₹',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        onChanged: (v) {
                          cfg['rent'] = double.tryParse(v.trim()) ?? cfg['rent'];
                        },
                      ),
                    ),
                    if (cfg['is_custom'] == true) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(Icons.delete_outline_rounded, size: 20, color: hg.danger),
                        onPressed: () => _removeSharingType(sharingNum),
                        tooltip: 'Remove $sharingNum-sharing',
                      ),
                    ],
                  ],
                ),
              );
            }),
            const SizedBox(height: 8),

            // Dynamic Higher Sharing up to 10-Share or Contact Admin Card
            Builder(
              builder: (context) {
                final maxSharing = _sharingConfigs.fold<int>(0, (prev, cfg) => (cfg['sharing'] as int) > prev ? (cfg['sharing'] as int) : prev);
                if (maxSharing < 10) {
                  return OutlinedButton.icon(
                    onPressed: _addNewSharingType,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: hg.brand,
                      side: BorderSide(color: hg.brand),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: Icon(Icons.add_circle_outline_rounded, size: 18, color: hg.brand),
                    label: Text('Add ${maxSharing + 1}-Share (Higher Sharing)', style: const TextStyle(fontWeight: FontWeight.w700)),
                  );
                } else {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: hg.vacatingSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: hg.vacating.withAlpha(80)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: hg.vacating, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Maximum 10-Share reached. Need higher capacity dorms (11+ beds)?',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.ink),
                          ),
                        ),
                        TextButton(
                          onPressed: _showContactAdminDialog,
                          child: Text('Contact Admin', style: TextStyle(fontWeight: FontWeight.w700, color: hg.vacating)),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // CARD 3: ADD NEW ROOM (Exact Onboarding Content & Visual Parity)
  Widget _buildAddNewRoomCard() {
    final hg = context.hg;
    return Card(
      elevation: 0,
      color: hg.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: hg.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add New Room',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: hg.ink),
            ),
            const SizedBox(height: 12),

            // Row 1: Floor & Room Number
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(_floorNumber),
                    initialValue: _floors.any((f) => f['number'] == _floorNumber)
                        ? _floorNumber
                        : (_floors.isNotEmpty ? _floors.first['number'] as int : 1),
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
                    onChanged: (_) => setState(() {}),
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
            const SizedBox(height: 12),

            // Row 2: Sharing & Rent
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

            // Row 3: AC Toggle
            SwitchListTile(
              title: Text('Air Conditioned (AC Room)', style: TextStyle(color: hg.ink)),
              value: _isAc,
              contentPadding: EdgeInsets.zero,
              activeThumbColor: hg.onBrand,
              activeTrackColor: hg.brand,
              onChanged: (v) => setState(() => _isAc = v),
            ),
            const SizedBox(height: 10),

            // Creative Live Room-Blueprint Bed Preview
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

            // Add Room Button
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
    );
  }

  // CARD 4: CONFIGURED BUILDING INVENTORY (With 1-Tap Cloner & Zero-Overflow Invariant)
  Widget _buildConfiguredInventoryCard() {
    final hg = context.hg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Configured Rooms',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: hg.ink),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: hg.vacantSoft, borderRadius: BorderRadius.circular(8)),
              child: Text('${_rooms.length} Rooms • ${_beds.length} Beds', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.vacant)),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (_rooms.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No rooms added yet. Use the form above to add rooms.', style: TextStyle(color: hg.inkMuted)),
            ),
          )
        else ...[
          ...(_rooms.map((r) => r['floor_number'] as int).toSet().toList()..sort()).map((floor) {
            final floorRooms = _rooms.where((r) => r['floor_number'] == floor).toList()
              ..sort((a, b) => (a['room_number'] as String).compareTo(b['room_number'] as String));
            final floorObj = _floors.firstWhere((f) => f['number'] == floor, orElse: () => {'name': floor == 0 ? 'Ground Floor' : 'Floor $floor'});
            final floorName = floorObj['name'] as String;
            final isExpanded = _expandedFloors.contains(floor);

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 0,
              color: hg.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isExpanded ? hg.brand.withAlpha(110) : hg.border,
                  width: isExpanded ? 1.4 : 1.0,
                ),
              ),
              child: Column(
                children: [
                  // Floor Header Bar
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
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(isExpanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded, size: 20, color: hg.brand),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '$floorName (${floorRooms.length} rooms)',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: hg.ink),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (floorRooms.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _cloneFloor(floor),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: hg.brandSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.copy_rounded, size: 12, color: hg.brand),
                                    const SizedBox(width: 4),
                                    Text('Clone Floor', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.brand)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Room Items inside Floor (Zero-Overflow Responsive Wrap)
                  if (isExpanded)
                    Padding(
                      padding: const EdgeInsets.all(10.0),
                      child: Column(
                        children: floorRooms.map((r) {
                          final roomId = r['id'] as String;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: hg.surfaceTonal,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: hg.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(color: hg.brandSoft, borderRadius: BorderRadius.circular(6)),
                                        child: Text('Room ${r['room_number']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.brand)),
                                      ),
                                      Text('${r['sharing_type']}-Share • ₹${(r['monthly_rent'] as num).toStringAsFixed(0)}/mo', style: TextStyle(fontSize: 11, color: hg.inkSecondary)),
                                      if (r['is_ac'] == true)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(color: hg.vacantSoft, borderRadius: BorderRadius.circular(4)),
                                          child: Text('AC', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: hg.vacant)),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.edit_outlined, size: 18, color: hg.inkSecondary),
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                      onPressed: () => _editRoom(roomId),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline_rounded, size: 18, color: hg.danger),
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                      onPressed: () => _removeRoom(roomId),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}
