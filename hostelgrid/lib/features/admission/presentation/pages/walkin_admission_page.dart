import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/app_date.dart';
import '../../../../core/utils/form_helpers.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../../../../core/widgets/hg_bed_illustration_tile.dart';
import '../../../../core/widgets/hg_empty_state.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../../core/widgets/phone_form_field.dart';
import '../../../bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import '../../../dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../../dues_collections/presentation/bloc/dues_bloc.dart';

class WalkInAdmissionPage extends StatefulWidget {
  final String? initialBedId;
  final String? residentId;
  final String? prefillName;
  final String? prefillPhone;
  final String? prefillDeposit;

  const WalkInAdmissionPage({
    super.key,
    this.initialBedId,
    this.residentId,
    this.prefillName,
    this.prefillPhone,
    this.prefillDeposit,
  });

  @override
  State<WalkInAdmissionPage> createState() => _WalkInAdmissionPageState();
}

class _WalkInAdmissionPageState extends State<WalkInAdmissionPage> {
  final _formKey = GlobalKey<FormState>();

  // Full Intake Fields (including optional Age)
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _occupationController = TextEditingController();
  final _companyController = TextEditingController();
  final _workAddressController = TextEditingController();
  final _rentController = TextEditingController();
  final _depositController = TextEditingController();
  late final TextEditingController _joiningDateController;
  late final TextEditingController _checkOutDateController;
  final _dailyRateController = TextEditingController(text: '250');
  final _dayWiseTotalController = TextEditingController(text: '2500');
  String _stayType = 'monthly';
  bool _pastMonthsAllPaid = true;
  int _pendingMonthsCount = 1;
  final _pendingMonthsController = TextEditingController(text: '1');
  String _paymentTenure = '1 Month Standard';
  bool _termsAcknowledged = true;
  bool _isAmountPaid = false;

  List<Map<String, dynamic>> _vacantBeds = [];
  List<Map<String, dynamic>> _allBeds = [];
  List<Map<String, dynamic>> _allResidents = [];
  Map<String, Map<String, dynamic>> _roomMap = {};
  String? _selectedBedId;
  String? _originalBedId;
  int? _selectedFloorFilter; // null = All
  int? _selectedSharingFilter; // null = All Sharing
  double _baseRentForSelectedBed = 6500.0;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _joiningDateController = TextEditingController(
      text: today.toIso8601String().substring(0, 10),
    );
    _checkOutDateController = TextEditingController(
      text: today.add(const Duration(days: 9)).toIso8601String().substring(0, 10),
    );
    _updateDayWiseTotal();
    if (widget.prefillName != null && widget.prefillName!.isNotEmpty) {
      _nameController.text = widget.prefillName!;
    }
    if (widget.prefillPhone != null && widget.prefillPhone!.isNotEmpty) {
      _phoneController.text = widget.prefillPhone!;
    }
    if (widget.prefillDeposit != null && widget.prefillDeposit!.isNotEmpty) {
      _depositController.text = widget.prefillDeposit!;
    }
    _loadBedsAndRooms();
  }

  @override
  void dispose() {
    _joiningDateController.dispose();
    _checkOutDateController.dispose();
    _dailyRateController.dispose();
    _dayWiseTotalController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _fatherNameController.dispose();
    _emergencyPhoneController.dispose();
    _addressController.dispose();
    _occupationController.dispose();
    _companyController.dispose();
    _workAddressController.dispose();
    _rentController.dispose();
    _depositController.dispose();
    _pendingMonthsController.dispose();
    super.dispose();
  }

  Future<void> _loadBedsAndRooms() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final beds = await db.getBeds();
      final rooms = await db.getRooms();
      final residents = await db.getResidents();

      final roomMap = <String, Map<String, dynamic>>{};
      for (final r in rooms) {
        roomMap[r['id'] as String] = r;
      }

      // Filter out orphan/leftover beds beyond the room's current sharing_type
      final letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'];
      final validBeds = <Map<String, dynamic>>[];
      for (final r in rooms) {
        final roomId = r['id'] as String;
        final sharingType = (r['sharing_type'] as num).toInt();
        final roomNumber = r['room_number'] as String;
        final allowedLabels = {
          for (int i = 0; i < sharingType && i < letters.length; i++) '$roomNumber-${letters[i]}',
        };
        final roomBeds = beds.where((b) => b['room_id'] == roomId).toList()
          ..sort((a, b) => (a['bed_label'] as String).compareTo(b['bed_label'] as String));
        for (final b in roomBeds) {
          final label = b['bed_label'] as String;
          if (allowedLabels.contains(label)) {
            validBeds.add(b);
          }
        }
      }

      String? selectedId = widget.initialBedId;

      if (widget.residentId != null) {
        final res = residents.firstWhere(
          (r) => r['id'] == widget.residentId,
          orElse: () => <String, dynamic>{},
        );
        if (res.isNotEmpty) {
          _nameController.text = res['name'] as String? ?? '';
          _phoneController.text = res['phone'] as String? ?? '';
          _ageController.text = res['age']?.toString() ?? '';
          _fatherNameController.text = res['father_name'] as String? ?? '';
          _emergencyPhoneController.text = res['emergency_phone'] as String? ?? '';
          _addressController.text = res['permanent_address'] as String? ?? '';
          _occupationController.text = res['occupation'] as String? ?? '';
          _companyController.text = res['company'] as String? ?? '';
          _workAddressController.text = res['work_address'] as String? ?? '';
          if (_occupationController.text.isEmpty && _companyController.text.isEmpty && res['workplace'] != null) {
            _occupationController.text = res['workplace'] as String;
          }
          final rentNum = (res['monthly_rent'] as num?)?.toDouble() ?? 6500.0;
          _rentController.text = rentNum.toInt().toString();
          final depNum = (res['security_deposit'] as num?)?.toDouble() ?? 10000.0;
          _depositController.text = depNum.toInt().toString();
          if (res['admission_date'] != null && (res['admission_date'] as String).isNotEmpty) {
            _joiningDateController.text = res['admission_date'] as String;
          }
          selectedId = res['bed_id'] as String? ?? widget.initialBedId;
          _originalBedId = selectedId;
        }
      }

      // ONLY truly vacant beds (available/vacant with no resident assigned) appear in allotment dropdown
      final vacant = validBeds.where((b) {
        final status = (b['status'] as String? ?? '').toLowerCase().trim();
        final isFree = (status == 'available' || status == 'vacant') && b['resident_id'] == null;
        if (widget.residentId != null) {
          return isFree || b['id'] == selectedId;
        }
        return isFree;
      }).toList();

      if (selectedId != null && widget.residentId == null) {
        final targetBed = validBeds.firstWhere(
          (b) => b['id'] == selectedId,
          orElse: () => <String, dynamic>{},
        );
        if (targetBed.isNotEmpty) {
          if (!vacant.any((b) => b['id'] == selectedId)) {
            vacant.insert(0, targetBed);
          }
          if (_nameController.text.isEmpty && targetBed['hold_name'] != null) {
            _nameController.text = targetBed['hold_name'] as String;
          }
          if (_phoneController.text.isEmpty && targetBed['hold_phone'] != null) {
            _phoneController.text = targetBed['hold_phone'] as String;
          }
          if (targetBed['hold_token'] != null && (targetBed['hold_token'] as num) > 0) {
            _depositController.text = (targetBed['hold_token'] as num).toInt().toString();
          }
        }
      }

      if (widget.residentId == null && _depositController.text.isEmpty) {
        if (sl.isRegistered<SharedPrefsService>()) {
          final savedDeposit = sl<SharedPrefsService>().getString('default_security_deposit');
          if (savedDeposit != null && savedDeposit.isNotEmpty) {
            final d = double.tryParse(savedDeposit);
            _depositController.text = d != null ? d.toInt().toString() : savedDeposit;
          } else {
            _depositController.text = '5000';
          }
        } else {
          _depositController.text = '5000';
        }
      }

      if (selectedId == null && vacant.isNotEmpty) {
        selectedId = vacant.first['id'] as String;
      }

      if (mounted) {
        setState(() {
          _allBeds = validBeds;
          _allResidents = residents;
          _vacantBeds = vacant;
          _roomMap = roomMap;
          _selectedBedId = selectedId;
          _isLoading = false;
        });

        if (selectedId != null) {
          _onBedSelected(selectedId, preserveCustomRent: widget.residentId != null);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onBedSelected(String bedId, {bool preserveCustomRent = false}) {
    final bed = _allBeds.firstWhere(
      (b) => b['id'] == bedId,
      orElse: () => _vacantBeds.firstWhere((vb) => vb['id'] == bedId, orElse: () => <String, dynamic>{}),
    );
    if (bed.isNotEmpty) {
      final roomId = bed['room_id'] as String? ?? '';
      final room = _roomMap[roomId];
      if (room != null) {
        final sharing = (room['sharing_type'] as num?)?.toInt() ?? 2;
        final roomRent = (room['monthly_rent'] as num?)?.toDouble() ?? 0.0;
        final rent = roomRent > 0 ? roomRent : (sharing == 1 ? 9000.0 : 6500.0);
        setState(() {
          _baseRentForSelectedBed = rent;
          if (!preserveCustomRent || _rentController.text.trim().isEmpty) {
            _rentController.text = rent.toInt().toString();
          }
        });
      }
    }
  }

  Future<void> _pickJoiningDate() async {
    final now = DateTime.now();
    DateTime initial = now;
    final parts = _joiningDateController.text.trim().split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        initial = DateTime(y, m, d);
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() {
        _joiningDateController.text = picked.toIso8601String().substring(0, 10);
        if (_stayType == 'day_wise') {
          _updateDayWiseTotal();
        }
      });
    }
  }

  DateTime? get _parsedJoiningDate {
    final parts = _joiningDateController.text.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  int get _elapsedMonths {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (joinDate.isAfter(today)) return 0;
    final idx = RentCycle.cycleIndexFor(joinDate, today);
    return idx >= 0 ? idx + 1 : 0;
  }

  bool get _isFutureJoiningDate {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null) return false;
    final now = DateTime.now();
    return joinDate.isAfter(DateTime(now.year, now.month, now.day));
  }

  bool get _isPastMonthJoining {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null) return false;
    final now = DateTime.now();
    return joinDate.year < now.year || (joinDate.year == now.year && joinDate.month < now.month);
  }

  DateTime? get _currentCycleStart {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null || _elapsedMonths < 1) return null;
    return RentCycle.cycleStart(joinDate, _elapsedMonths - 1);
  }

  DateTime? get _currentCycleEnd {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null || _elapsedMonths < 1) return null;
    return RentCycle.cycleEnd(joinDate, _elapsedMonths - 1);
  }

  DateTime? get _nextDueStart {
    final joinDate = _parsedJoiningDate;
    if (joinDate == null || _elapsedMonths < 1) return null;
    return RentCycle.cycleStart(joinDate, _elapsedMonths);
  }

  int get _computedStayDays {
    final start = DateTime.tryParse(_joiningDateController.text.trim());
    final end = DateTime.tryParse(_checkOutDateController.text.trim());
    if (start == null || end == null) return 1;
    final diff = end.difference(start).inDays + 1;
    return diff > 0 ? diff : 1;
  }

  double get _computedDiscount {
    final rate = double.tryParse(_dailyRateController.text.trim()) ?? 0.0;
    final total = double.tryParse(_dayWiseTotalController.text.trim()) ?? 0.0;
    final standardTotal = _computedStayDays * rate;
    final disc = standardTotal - total;
    return disc > 0 ? disc : 0.0;
  }

  void _updateDayWiseTotal() {
    final rate = double.tryParse(_dailyRateController.text.trim()) ?? 250.0;
    final total = _computedStayDays * rate;
    _dayWiseTotalController.text = total.toInt().toString();
  }

  Future<void> _pickCheckOutDate() async {
    final now = DateTime.now();
    DateTime initial = now.add(const Duration(days: 9));
    final parts = _checkOutDateController.text.trim().split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        initial = DateTime(y, m, d);
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() {
        _checkOutDateController.text = picked.toIso8601String().substring(0, 10);
        _updateDayWiseTotal();
      });
    }
  }
  void _adjustRent(double delta) {
    final current = double.tryParse(_rentController.text.trim()) ?? _baseRentForSelectedBed;
    final updated = (current + delta).clamp(1000.0, 99000.0);
    setState(() {
      _rentController.text = updated.toStringAsFixed(0);
    });
  }

  List<Map<String, dynamic>> get _filteredBeds {
    return _vacantBeds.where((b) {
      final roomId = b['room_id'] as String? ?? '';
      final room = _roomMap[roomId];
      final floor = (room?['floor_number'] as num?)?.toInt() ?? 1;
      final sharing = (room?['sharing_type'] as num?)?.toInt() ?? 2;

      final matchesFloor = _selectedFloorFilter == null || floor == _selectedFloorFilter;
      final matchesSharing = _selectedSharingFilter == null || sharing == _selectedSharingFilter;

      return matchesFloor && matchesSharing;
    }).toList();
  }

  Set<int> get _availableSharings {
    final sharings = <int>{};
    for (final b in _vacantBeds) {
      final roomId = b['room_id'] as String? ?? '';
      final room = _roomMap[roomId];
      if (room != null) {
        sharings.add((room['sharing_type'] as num?)?.toInt() ?? 2);
      }
    }
    return sharings;
  }

  void _syncSelectedBedWithFilters() {
    final validBeds = _filteredBeds;
    if (validBeds.isNotEmpty && !validBeds.any((b) => b['id'] == _selectedBedId)) {
      _selectedBedId = validBeds.first['id'] as String;
      _onBedSelected(_selectedBedId!);
    } else if (validBeds.isEmpty) {
      _selectedBedId = null;
    }
  }

  Set<int> get _availableFloors {
    final floors = <int>{};
    for (final b in _vacantBeds) {
      final roomId = b['room_id'] as String? ?? '';
      final room = _roomMap[roomId];
      if (room != null) {
        floors.add((room['floor_number'] as num?)?.toInt() ?? 1);
      }
    }
    return floors;
  }

  Future<void> _submitAdmission() async {
    if (!_formKey.currentState!.validate()) {
      scrollToFirstFormError(_formKey.currentContext);
      return;
    }
    if (_selectedBedId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an available bed.'),
          backgroundColor: AppColors.roseNotice,
        ),
      );
      return;
    }

    if (!_termsAcknowledged) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please acknowledge the 13 House Rules sign-off before admitting.'),
          backgroundColor: AppColors.roseNotice,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final db = sl<DatabaseService>();
      final bed = _vacantBeds.firstWhere((b) => b['id'] == _selectedBedId);
      final roomId = bed['room_id'] as String? ?? '';
      final room = _roomMap[roomId];
      final bedLabel = bed['bed_label'] as String? ?? 'Bed';
      final roomNumber = room?['room_number'] as String? ?? '';

      final rent = double.tryParse(_rentController.text.trim()) ?? 6500.0;
      final deposit = double.tryParse(_depositController.text.trim()) ?? 10000.0;

      if (widget.residentId != null) {
        // Edit Mode: update existing resident in SQLite
        await db.updateResident({
          'id': widget.residentId!,
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'age': int.tryParse(_ageController.text.trim()),
          'bed_id': _selectedBedId,
          'room_id': roomId,
          'monthly_rent': rent,
          'security_deposit': deposit,
          'admission_date': _joiningDateController.text.trim(),
          'father_name': _fatherNameController.text.trim(),
          'emergency_phone': _emergencyPhoneController.text.trim(),
          'permanent_address': _addressController.text.trim(),
          'occupation': _occupationController.text.trim(),
          'company': _companyController.text.trim(),
          'work_address': _workAddressController.text.trim(),
          'workplace': [
            _occupationController.text.trim(),
            if (_companyController.text.trim().isNotEmpty) '@ ${_companyController.text.trim()}',
            if (_workAddressController.text.trim().isNotEmpty) '(${_workAddressController.text.trim()})',
          ].join(' '),
        });

        // If bed changed, update bed allocation
        if (_originalBedId != null && _originalBedId != _selectedBedId) {
          await db.transferResident(
            residentId: widget.residentId!,
            fromBedId: _originalBedId!,
            toBedId: _selectedBedId!,
            toRoomId: roomId,
            newRent: rent,
          );
        }

        if (sl.isRegistered<BedMatrixBloc>()) {
          sl<BedMatrixBloc>().add(const LoadBedMatrix());
        }
        if (sl.isRegistered<DuesBloc>()) {
          sl<DuesBloc>().add(const LoadDues());
        }
        if (sl.isRegistered<DashboardBloc>()) {
          sl<DashboardBloc>().add(const LoadDashboardMetrics());
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${_nameController.text.trim()} details updated.'),
              backgroundColor: context.hg.vacant,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop(true);
          }
        }
        return;
      }

      final resId = 'res_${DateTime.now().millisecondsSinceEpoch}';

      double balanceDue = rent;
      final isFeePaid = _stayType == 'day_wise'
          ? _isAmountPaid
          : (_isPastMonthJoining ? _pastMonthsAllPaid : _isAmountPaid);

      if (_stayType == 'day_wise') {
        final total = double.tryParse(_dayWiseTotalController.text.trim()) ?? 0.0;
        balanceDue = _isAmountPaid ? 0.0 : total;
      } else if (_isPastMonthJoining) {
        if (_pastMonthsAllPaid) {
          balanceDue = 0.0;
        } else {
          balanceDue = rent * _pendingMonthsCount;
        }
      } else {
        balanceDue = _isAmountPaid ? 0.0 : rent;
      }

      await db.admitResident(
        resident: {
          'id': resId,
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'age': int.tryParse(_ageController.text.trim()),
          'bed_id': _selectedBedId,
          'room_id': roomId,
          'bed_label': bedLabel,
          'room_number': roomNumber,
          'admission_date': _joiningDateController.text.trim(),
          'monthly_rent': rent,
          'security_deposit': deposit,
          'balance_due': balanceDue,
          'is_fee_paid': isFeePaid,
          'stay_type': _stayType,
          'past_months_paid': _pastMonthsAllPaid,
          'pending_months_count': _pendingMonthsCount,
          'start_date': _joiningDateController.text.trim(),
          'end_date': _stayType == 'day_wise' ? _checkOutDateController.text.trim() : null,
          'stay_days': _stayType == 'day_wise' ? _computedStayDays : null,
          'daily_rate': _stayType == 'day_wise' ? double.tryParse(_dailyRateController.text.trim()) : null,
          'discount': _stayType == 'day_wise' ? _computedDiscount : null,
          'day_wise_amount': _stayType == 'day_wise' ? double.tryParse(_dayWiseTotalController.text.trim()) : null,
          'father_name': _fatherNameController.text.trim(),
          'emergency_phone': _emergencyPhoneController.text.trim(),
          'permanent_address': _addressController.text.trim(),
          'occupation': _occupationController.text.trim(),
          'company': _companyController.text.trim(),
          'work_address': _workAddressController.text.trim(),
          'workplace': [
            _occupationController.text.trim(),
            if (_companyController.text.trim().isNotEmpty) '@ ${_companyController.text.trim()}',
            if (_workAddressController.text.trim().isNotEmpty) '(${_workAddressController.text.trim()})',
          ].join(' '),
        },
        bedId: _selectedBedId!,
      );

      if (sl.isRegistered<BedMatrixBloc>()) {
        sl<BedMatrixBloc>().add(const LoadBedMatrix());
      }
      if (sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
      if (sl.isRegistered<DashboardBloc>()) {
        sl<DashboardBloc>().add(const LoadDashboardMetrics());
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_nameController.text.trim()} admitted to Bed $bedLabel.'),
            backgroundColor: context.hg.vacant,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error admitting resident: $e'),
            backgroundColor: AppColors.roseNotice,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final filtered = _filteredBeds;
    final floors = _availableFloors.toList()..sort();
    final currentRent = double.tryParse(_rentController.text.trim()) ?? _baseRentForSelectedBed;
    final isCustomRent = (currentRent - _baseRentForSelectedBed).abs() > 0.01;

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: Text(widget.residentId != null ? 'Edit Resident Profile' : '60s Walk-in Admission'),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: hg.brand))
          : _vacantBeds.isEmpty
              ? HgEmptyState(
                  icon: Icons.hotel_outlined,
                  title: 'No Vacant Beds Available',
                  message: 'All beds in the property are currently occupied or reserved. Add rooms or vacate a bed to admit residents.',
                  actionLabel: 'View Bed Matrix',
                  onAction: () => context.go('/matrix'),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Compact 3-Step Visual Section Strip
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: hg.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: hg.border),
                            boxShadow: hg.cardShadow,
                          ),
                          child: Row(
                            children: [
                              _AdmissionStepPill(
                                index: '1',
                                label: 'Bed',
                                active: _selectedBedId != null,
                              ),
                              Expanded(child: Divider(color: hg.border, indent: 6, endIndent: 6)),
                              _AdmissionStepPill(
                                index: '2',
                                label: 'Resident',
                                active: _nameController.text.trim().isNotEmpty,
                              ),
                              Expanded(child: Divider(color: hg.border, indent: 6, endIndent: 6)),
                              _AdmissionStepPill(
                                index: '3',
                                label: 'Billing',
                                active: currentRent > 0,
                              ),
                            ],
                          ),
                        ),

                        // Section 1: Bed Allotment
                        HgSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.bedDuotone,
                                    color: hg.brand,
                                    background: hg.brandSoft,
                                    size: 34,
                                    iconSize: 18,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '1. Bed Allotment',
                                    style: AppTheme.display(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: hg.ink,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Floor Filter Chips
                              Text('Floor Filter', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.inkSecondary)),
                              const SizedBox(height: 6),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: const Text('All Floors'),
                                      labelStyle: TextStyle(
                                        color: _selectedFloorFilter == null ? hg.onBrand : hg.ink,
                                        fontWeight: _selectedFloorFilter == null ? FontWeight.w700 : FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                      selected: _selectedFloorFilter == null,
                                      selectedColor: hg.brand,
                                      backgroundColor: hg.surfaceTonal,
                                      side: BorderSide(color: _selectedFloorFilter == null ? hg.brand : hg.border),
                                      checkmarkColor: hg.onBrand,
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                                      onSelected: (_) {
                                        setState(() {
                                          _selectedFloorFilter = null;
                                          _syncSelectedBedWithFilters();
                                        });
                                      },
                                    ),
                                    ...floors.map((fl) => Padding(
                                          padding: const EdgeInsets.only(left: 6),
                                          child: ChoiceChip(
                                            label: Text(fl == 0 ? 'Ground' : 'Floor $fl'),
                                            labelStyle: TextStyle(
                                              color: _selectedFloorFilter == fl ? hg.onBrand : hg.ink,
                                              fontWeight: _selectedFloorFilter == fl ? FontWeight.w700 : FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                            selected: _selectedFloorFilter == fl,
                                            selectedColor: hg.brand,
                                            backgroundColor: hg.surfaceTonal,
                                            side: BorderSide(color: _selectedFloorFilter == fl ? hg.brand : hg.border),
                                            checkmarkColor: hg.onBrand,
                                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                                            onSelected: (_) {
                                              setState(() {
                                                _selectedFloorFilter = fl;
                                                _syncSelectedBedWithFilters();
                                              });
                                            },
                                          ),
                                        )),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Sharing Filter Chips
                              Text('Sharing Filter', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.inkSecondary)),
                              const SizedBox(height: 6),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: const Text('All Sharing'),
                                      labelStyle: TextStyle(
                                        color: _selectedSharingFilter == null ? hg.onBrand : hg.ink,
                                        fontWeight: _selectedSharingFilter == null ? FontWeight.w700 : FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                      selected: _selectedSharingFilter == null,
                                      selectedColor: hg.brand,
                                      backgroundColor: hg.surfaceTonal,
                                      side: BorderSide(color: _selectedSharingFilter == null ? hg.brand : hg.border),
                                      checkmarkColor: hg.onBrand,
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                                      onSelected: (_) {
                                        setState(() {
                                          _selectedSharingFilter = null;
                                          _syncSelectedBedWithFilters();
                                        });
                                      },
                                    ),
                                    ...(_availableSharings.toList()..sort()).map((sh) => Padding(
                                          padding: const EdgeInsets.only(left: 6),
                                          child: ChoiceChip(
                                            label: Text('$sh-Share'),
                                            labelStyle: TextStyle(
                                              color: _selectedSharingFilter == sh ? hg.onBrand : hg.ink,
                                              fontWeight: _selectedSharingFilter == sh ? FontWeight.w700 : FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                            selected: _selectedSharingFilter == sh,
                                            selectedColor: hg.brand,
                                            backgroundColor: hg.surfaceTonal,
                                            side: BorderSide(color: _selectedSharingFilter == sh ? hg.brand : hg.border),
                                            checkmarkColor: hg.onBrand,
                                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                                            onSelected: (_) {
                                              setState(() {
                                                _selectedSharingFilter = sh;
                                                _syncSelectedBedWithFilters();
                                              });
                                            },
                                          ),
                                        )),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Interactive Horizontal Visual Bed Picker Cards
                              if (filtered.isNotEmpty) ...[
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  clipBehavior: Clip.none,
                                  child: Row(
                                    children: filtered.take(12).map((b) {
                                      final bedId = b['id'] as String;
                                      final bedLabel = b['bed_label'] as String? ?? 'Bed';
                                      final room = _roomMap[b['room_id'] as String? ?? ''];
                                      final roomNum = room?['room_number'] ?? '';
                                      final sharing = room?['sharing_type'] ?? 2;
                                      final rent = (room?['monthly_rent'] as num?)?.toDouble() ?? 6500;
                                      final isAc = room?['is_ac'] == 1 || room?['is_ac'] == true;
                                      final isSelected = _selectedBedId == bedId;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 8),
                                        child: InkWell(
                                          onTap: () {
                                            setState(() => _selectedBedId = bedId);
                                            _onBedSelected(bedId);
                                          },
                                          borderRadius: BorderRadius.circular(13),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            width: 136,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? hg.vault
                                                  : hg.surface,
                                              borderRadius: BorderRadius.circular(13),
                                              border: Border.all(
                                                color: isSelected
                                                    ? hg.brandPressed
                                                    : hg.border,
                                                width: isSelected ? 1.5 : 1,
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.center,
                                              children: [
                                                HgMiniBedGraphic(
                                                  state: HgBedVisualState.vacant,
                                                  width: 24,
                                                  height: 32,
                                                  onBlueprint: isSelected,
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
                                                              bedLabel,
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: AppTheme.display(
                                                                fontSize: 13,
                                                                fontWeight: FontWeight.w800,
                                                                color: isSelected
                                                                    ? Colors.white
                                                                    : hg.ink,
                                                              ),
                                                            ),
                                                          ),
                                                          if (isAc)
                                                            Icon(
                                                              Icons.ac_unit_rounded,
                                                              size: 11,
                                                              color: isSelected
                                                                  ? const Color(0xFF99F6E4)
                                                                  : hg.occupied,
                                                            ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        'Rm $roomNum · ${sharing}Sh',
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          color: isSelected
                                                              ? const Color(0xFFCCFBF1)
                                                              : hg.inkMuted,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${AppCurrency.format(rent)}/mo',
                                                        style: AppTheme.display(
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: isSelected
                                                              ? Colors.white
                                                              : hg.ink,
                                                          tabular: true,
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
                                    }).toList(),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              // Vacant Bed Dropdown (synced with visual cards above)
                              DropdownButtonFormField<String>(
                                key: ValueKey('${_selectedFloorFilter}_${_selectedSharingFilter}_$_selectedBedId'),
                                initialValue: _filteredBeds.any((b) => b['id'] == _selectedBedId) ? _selectedBedId : (_filteredBeds.isNotEmpty ? _filteredBeds.first['id'] as String : null),
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'Select Vacant Bed *',
                                  prefixIcon: Icon(HgIcons.bed, color: hg.brand, size: 19),
                                  helperText: filtered.isEmpty ? 'No vacant beds found for this filter combination' : null,
                                ),
                                items: filtered.map((b) {
                                  final bedId = b['id'] as String;
                                  final bedLabel = b['bed_label'] as String? ?? 'Bed';
                                  final roomId = b['room_id'] as String? ?? '';
                                  final room = _roomMap[roomId];
                                  final roomNum = room?['room_number'] ?? '';
                                  final floorNum = room?['floor_number'] ?? 1;
                                  final sharing = room?['sharing_type'] ?? 2;
                                  final rent = room?['monthly_rent'] ?? 6500;
                                  final isHold = (b['status'] as String? ?? '').toLowerCase().contains('hold');

                                  return DropdownMenuItem<String>(
                                    value: bedId,
                                    child: Text(
                                      isHold
                                          ? 'Bed $bedLabel · Rm $roomNum (Hold: ${b['hold_name'] ?? "Booked"})'
                                          : 'Bed $bedLabel · Rm $roomNum (Fl $floorNum, ${sharing}Sh, ${AppCurrency.format(rent is num ? rent : 0)})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: isHold ? hg.advanceHold : hg.ink,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                validator: (v) => (v == null || v.isEmpty) ? 'Please select a vacant bed' : null,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedBedId = val);
                                    _onBedSelected(val);
                                  }
                                },
                              ),
                              const SizedBox(height: 12),

                              _buildRoommateCompatibilityCard(hg),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Section 2: Resident Identity & Stay Model
                        HgSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.userPlusDuotone,
                                    color: hg.brand,
                                    background: hg.brandSoft,
                                    size: 34,
                                    iconSize: 17,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '2. Resident Details',
                                    style: AppTheme.display(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Full Name (updates live step indicator immediately)
                              TextFormField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Full Name *',
                                  hintText: 'e.g. Rahul Sharma',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) return 'Full name is required';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              // Phone Number (counterText: '' eliminates dangling 0/10 gap)
                              PhoneFormField(
                                controller: _phoneController,
                                isRequired: true,
                                fieldName: 'Mobile number',
                                decoration: const InputDecoration(
                                  labelText: '10-Digit Mobile Number *',
                                  hintText: '9876543210',
                                  prefixText: '+91 ',
                                  prefixIcon: Icon(Icons.phone_android_outlined),
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Age (Optional)
                              TextFormField(
                                key: const Key('resident_age_field'),
                                controller: _ageController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(3),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Age (Optional)',
                                  hintText: 'e.g. 24',
                                  suffixText: 'years',
                                  prefixIcon: Icon(Icons.cake_outlined),
                                ),
                                validator: (v) {
                                  if (v != null && v.trim().isNotEmpty) {
                                    final age = int.tryParse(v.trim());
                                    if (age == null || age < 10 || age > 110) {
                                      return 'Enter a valid age (10–110)';
                                    }
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              // Father / Guardian Name
                              TextFormField(
                                controller: _fatherNameController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Father / Guardian Name (Optional)',
                                  hintText: 'e.g. Ramesh Sharma',
                                  prefixIcon: Icon(Icons.family_restroom_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Emergency / Parent Phone
                              PhoneFormField(
                                controller: _emergencyPhoneController,
                                isRequired: false,
                                fieldName: 'Emergency contact',
                                decoration: const InputDecoration(
                                  labelText: 'Parent / Emergency Contact (Optional)',
                                  hintText: '9123456780',
                                  prefixText: '+91 ',
                                  prefixIcon: Icon(Icons.contact_phone_outlined),
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Stay Type Selection
                              Text(
                                'Stay & Billing Model',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: hg.ink),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: ChoiceChip(
                                      label: const Center(child: Text('Monthly Resident')),
                                      labelStyle: TextStyle(
                                        color: _stayType == 'monthly' ? Colors.white : hg.ink,
                                        fontWeight: _stayType == 'monthly' ? FontWeight.w700 : FontWeight.w500,
                                      ),
                                      selected: _stayType == 'monthly',
                                      selectedColor: hg.brand,
                                      backgroundColor: hg.surfaceTonal,
                                      side: BorderSide(color: _stayType == 'monthly' ? hg.brand : hg.border),
                                      checkmarkColor: Colors.white,
                                      onSelected: (_) => setState(() => _stayType = 'monthly'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ChoiceChip(
                                      label: const Center(child: Text('Day-Wise Stay')),
                                      labelStyle: TextStyle(
                                        color: _stayType == 'day_wise' ? Colors.white : hg.ink,
                                        fontWeight: _stayType == 'day_wise' ? FontWeight.w700 : FontWeight.w500,
                                      ),
                                      selected: _stayType == 'day_wise',
                                      selectedColor: hg.brand,
                                      backgroundColor: hg.surfaceTonal,
                                      side: BorderSide(color: _stayType == 'day_wise' ? hg.brand : hg.border),
                                      checkmarkColor: Colors.white,
                                      onSelected: (_) {
                                        setState(() {
                                          _stayType = 'day_wise';
                                          _updateDayWiseTotal();
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              if (_stayType == 'monthly') ...[
                                TextFormField(
                                  controller: _joiningDateController,
                                  readOnly: true,
                                  onTap: _pickJoiningDate,
                                  decoration: InputDecoration(
                                    labelText: 'Date of Joining *',
                                    hintText: 'YYYY-MM-DD',
                                    prefixIcon: const Icon(Icons.calendar_today_rounded),
                                    suffixIcon: IconButton(
                                      icon: Icon(Icons.event_rounded, color: hg.brand),
                                      onPressed: _pickJoiningDate,
                                    ),
                                  ),
                                ),
                                if (_isFutureJoiningDate) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: hg.vacatingSoft,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: hg.vacatingBorder),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.bookmark_added_rounded, color: hg.vacating, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Advance Booking: Resident scheduled to join on ${_joiningDateController.text.trim()}. Bed reserved; first rent scheduled for arrival.',
                                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.vacating),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else if (_isPastMonthJoining) ...[
                                  const SizedBox(height: 10),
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
                                            Icon(Icons.history_rounded, color: hg.vacant, size: 18),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Past Tenure Detected: Joined $_elapsedMonths month(s) ago (${_joiningDateController.text.trim()})',
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: hg.ink),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        InkWell(
                                          onTap: () => setState(() {
                                            _pastMonthsAllPaid = !_pastMonthsAllPaid;
                                            if (_pastMonthsAllPaid) _isAmountPaid = true;
                                          }),
                                          borderRadius: BorderRadius.circular(8),
                                          child: Row(
                                            children: [
                                              Checkbox(
                                                value: _pastMonthsAllPaid,
                                                activeColor: hg.vacant,
                                                onChanged: (v) => setState(() {
                                                  _pastMonthsAllPaid = v ?? true;
                                                  if (_pastMonthsAllPaid) _isAmountPaid = true;
                                                }),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  'Resident has paid all past months fee successfully',
                                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.ink),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (_pastMonthsAllPaid) ...[
                                          const SizedBox(height: 6),
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: hg.vacantSoft,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: hg.vacantBorder),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(Icons.check_circle_rounded, color: hg.vacant, size: 16),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Text(
                                                        'All $_elapsedMonths past cycles settled (Balance: ₹0)',
                                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.vacant),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (_currentCycleStart != null && _currentCycleEnd != null && _nextDueStart != null) ...[
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    '• Current billing period: ${AppDate.display(RentCycle.fmt(_currentCycleStart!))} to ${AppDate.display(RentCycle.fmt(_currentCycleEnd!))}\n'
                                                    '• Next rent due date: ${AppDate.display(RentCycle.fmt(_nextDueStart!))}',
                                                    style: TextStyle(fontSize: 11, color: hg.inkSecondary, height: 1.35),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ] else ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: hg.dangerSoft,
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: hg.dangerBorder),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'How many months are pending / unpaid?',
                                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.danger),
                                                ),
                                                const SizedBox(height: 8),
                                                Row(
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.remove_circle_outline),
                                                      color: hg.danger,
                                                      onPressed: _pendingMonthsCount > 1
                                                          ? () => setState(() {
                                                                _pendingMonthsCount--;
                                                                _pendingMonthsController.text = '$_pendingMonthsCount';
                                                              })
                                                          : null,
                                                    ),
                                                    SizedBox(
                                                      width: 70,
                                                      child: TextFormField(
                                                        controller: _pendingMonthsController,
                                                        keyboardType: TextInputType.number,
                                                        textAlign: TextAlign.center,
                                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: hg.ink),
                                                        decoration: const InputDecoration(
                                                          contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                                                        ),
                                                        onChanged: (val) {
                                                          final n = int.tryParse(val.trim());
                                                          if (n != null && n >= 1 && n <= _elapsedMonths) {
                                                            setState(() => _pendingMonthsCount = n);
                                                          }
                                                        },
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text('Month(s)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.ink)),
                                                    IconButton(
                                                      icon: const Icon(Icons.add_circle_outline),
                                                      color: hg.danger,
                                                      onPressed: _pendingMonthsCount < _elapsedMonths
                                                          ? () => setState(() {
                                                                _pendingMonthsCount++;
                                                                _pendingMonthsController.text = '$_pendingMonthsCount';
                                                              })
                                                          : null,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  '• $_pendingMonthsCount pending due bill(s) will be generated for payment collection.\n'
                                                  '• Total pending rent dues: ₹${(_pendingMonthsCount * (double.tryParse(_rentController.text.trim()) ?? 6500.0)).toStringAsFixed(0)}\n'
                                                  '• Earlier ${_elapsedMonths - _pendingMonthsCount} month(s) will be recorded as settled receipts.',
                                                  style: TextStyle(fontSize: 11, color: hg.inkSecondary, height: 1.35),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),

                                DropdownButtonFormField<String>(
                                  initialValue: _paymentTenure,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Payment Tenure',
                                    prefixIcon: Icon(Icons.schedule_rounded),
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: '1 Month Standard', child: Text('1 Month Standard')),
                                    DropdownMenuItem(value: '15-Day Fortnightly', child: Text('15-Day Fortnightly')),
                                    DropdownMenuItem(value: '2 Months Advance', child: Text('2 Months Advance')),
                                    DropdownMenuItem(value: '3 Months Advance', child: Text('3 Months Advance')),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) setState(() => _paymentTenure = val);
                                  },
                                ),
                              ] else ...[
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
                                          Expanded(
                                            child: TextFormField(
                                              controller: _joiningDateController,
                                              readOnly: true,
                                              onTap: _pickJoiningDate,
                                              decoration: const InputDecoration(
                                                labelText: 'Check-in Date *',
                                                hintText: 'YYYY-MM-DD',
                                                prefixIcon: Icon(Icons.login_rounded, size: 18),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _checkOutDateController,
                                              readOnly: true,
                                              onTap: _pickCheckOutDate,
                                              decoration: const InputDecoration(
                                                labelText: 'Check-out Date *',
                                                hintText: 'YYYY-MM-DD',
                                                prefixIcon: Icon(Icons.logout_rounded, size: 18),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: hg.brandSoft,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'Stay Duration: $_computedStayDays Day(s)',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.brand),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextFormField(
                                              controller: _dailyRateController,
                                              keyboardType: TextInputType.number,
                                              decoration: const InputDecoration(
                                                labelText: 'Rate per Day (₹) *',
                                                prefixText: '₹ ',
                                              ),
                                              onChanged: (_) => setState(_updateDayWiseTotal),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _dayWiseTotalController,
                                              keyboardType: TextInputType.number,
                                              decoration: const InputDecoration(
                                                labelText: 'Total Amount (₹) *',
                                                prefixText: '₹ ',
                                                helperText: 'Editable for discount',
                                              ),
                                              onChanged: (_) => setState(() {}),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (_computedDiscount > 0) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          '₹${_computedDiscount.toStringAsFixed(0)} discount applied (Standard: ₹${(_computedStayDays * (double.tryParse(_dailyRateController.text.trim()) ?? 0.0)).toStringAsFixed(0)})',
                                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.vacant),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Section 3: Background & Address
                        HgSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.buildingsDuotone,
                                    color: hg.advanceHold,
                                    background: hg.advanceHoldSoft,
                                    size: 34,
                                    iconSize: 17,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '3. Address & Occupation',
                                      style: AppTheme.display(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: hg.surfaceTonal,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Optional',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: hg.inkMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _addressController,
                                decoration: const InputDecoration(
                                  labelText: 'Permanent Address (Optional)',
                                  hintText: 'H.No, Street, City, State, PIN',
                                  prefixIcon: Icon(Icons.home_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _occupationController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Occupation (Optional)',
                                  hintText: 'e.g. Software Engineer / Student',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _companyController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Company / Workplace Name (Optional)',
                                  hintText: 'e.g. Viprata / Infosys',
                                  prefixIcon: Icon(Icons.business_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _workAddressController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Work / Office Address (Optional)',
                                  hintText: 'e.g. Hyderabad, Miyapur / Hitec City',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Section 4: Rent & Deposit
                        HgSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  HgDuotoneBadge(
                                    icon: HgIcons.walletDuotone,
                                    color: hg.vacant,
                                    background: hg.vacantSoft,
                                    size: 34,
                                    iconSize: 17,
                                    radius: 10,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '4. Rent & Deposit Customization',
                                      style: AppTheme.display(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                                    ),
                                  ),
                                  if (isCustomRent)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: hg.vacatingSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        currentRent > _baseRentForSelectedBed
                                            ? '+₹${(currentRent - _baseRentForSelectedBed).toStringAsFixed(0)}'
                                            : '-₹${(_baseRentForSelectedBed - currentRent).toStringAsFixed(0)}',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.vacating),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _rentController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                decoration: InputDecoration(
                                  labelText: 'Monthly Rent per Resident (₹)',
                                  hintText: 'e.g. ${_baseRentForSelectedBed.toStringAsFixed(0)}',
                                  prefixIcon: const Icon(Icons.currency_rupee),
                                  helperText: 'Room base rent: ${AppCurrency.format(_baseRentForSelectedBed)}/mo',
                                  helperMaxLines: 2,
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v != null && v.trim().isNotEmpty) {
                                    final num = double.tryParse(v.trim());
                                    if (num == null || num <= 0) return 'Invalid rent amount';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 6,
                                children: [
                                  ActionChip(
                                    label: const Text('- ₹500'),
                                    onPressed: () => _adjustRent(-500),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  ActionChip(
                                    label: Text('Base ${AppCurrency.format(_baseRentForSelectedBed)}'),
                                    onPressed: () => setState(() {
                                      _rentController.text = _baseRentForSelectedBed.toStringAsFixed(0);
                                    }),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  ActionChip(
                                    label: const Text('+ ₹500'),
                                    onPressed: () => _adjustRent(500),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              TextFormField(
                                controller: _depositController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                decoration: const InputDecoration(
                                  labelText: 'Security Deposit (₹)',
                                  hintText: 'e.g. 5000',
                                  prefixIcon: Icon(Icons.security_outlined),
                                ),
                                validator: (v) {
                                  if (v != null && v.trim().isNotEmpty) {
                                    final num = double.tryParse(v.trim());
                                    if (num == null || num < 0) return 'Invalid deposit amount';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),

                              if (!_isPastMonthJoining) ...[
                                InkWell(
                                  onTap: () => setState(() => _isAmountPaid = !_isAmountPaid),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _isAmountPaid ? hg.vacantSoft : hg.surfaceTonal,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _isAmountPaid ? hg.vacant : hg.border,
                                        width: _isAmountPaid ? 1.4 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Checkbox(
                                          value: _isAmountPaid,
                                          activeColor: hg.vacant,
                                          onChanged: (v) => setState(() => _isAmountPaid = v ?? false),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Already Amount Paid',
                                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: hg.ink),
                                              ),
                                              Text(
                                                _isAmountPaid
                                                    ? (_stayType == 'day_wise'
                                                        ? 'Stay fee of ₹${_dayWiseTotalController.text.trim()} paid on check-in. No pending due.'
                                                        : 'First month rent paid on joining date. No pending due.')
                                                    : (_stayType == 'day_wise'
                                                        ? 'Day-wise fee of ₹${_dayWiseTotalController.text.trim()} added to pending dues.'
                                                        : 'Not paid yet. Will be added to pending dues.'),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: _isAmountPaid ? hg.vacant : hg.inkMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],

                              InkWell(
                                onTap: () => setState(() => _termsAcknowledged = !_termsAcknowledged),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Checkbox(
                                        value: _termsAcknowledged,
                                        activeColor: hg.brand,
                                        onChanged: (v) => setState(() => _termsAcknowledged = v ?? false),
                                      ),
                                      Expanded(
                                        child: Text(
                                          'Tenant explicitly acknowledged 13 House Rules (₹500 linen damage, ban on heaters/cooking/liquor, and vacating notice policy).',
                                          style: TextStyle(fontSize: 11.5, color: hg.inkSecondary, height: 1.4),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: _isSubmitting ? null : _submitAdmission,
                            icon: _isSubmitting
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: hg.onBrand, strokeWidth: 2),
                                  )
                                : const Icon(Icons.check_circle_outline_rounded),
                            label: Text(
                              _isSubmitting
                                  ? 'Saving Details...'
                                  : (widget.residentId != null ? 'Save Resident Details' : 'Admit Resident & Lock Bed'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: hg.brand,
                              foregroundColor: hg.onBrand,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }

  List<Map<String, dynamic>> _getRoommatesForSelectedBed() {
    if (_selectedBedId == null) return [];
    final selectedBed = _allBeds.firstWhere((b) => b['id'] == _selectedBedId, orElse: () => <String, dynamic>{});
    if (selectedBed.isEmpty) return [];
    final roomId = selectedBed['room_id'] as String? ?? '';

    final otherOccupiedBeds = _allBeds.where((b) {
      if (b['room_id'] != roomId || b['id'] == _selectedBedId) return false;
      final resId = b['resident_id'] as String?;
      if (resId == null || resId.isEmpty) return false;
      if (widget.residentId != null && resId == widget.residentId) return false;
      return true;
    }).toList();

    final roommates = <Map<String, dynamic>>[];
    for (final b in otherOccupiedBeds) {
      final resId = b['resident_id'] as String;
      final res = _allResidents.firstWhere((r) => r['id'] == resId, orElse: () => <String, dynamic>{});
      if (res.isNotEmpty) {
        roommates.add({
          'name': res['name'] ?? 'Resident',
          'workplace': res['workplace'] ?? '',
          'bed_label': b['bed_label'] ?? 'Bed',
          'phone': res['phone'] ?? '',
        });
      }
    }
    return roommates;
  }

  Widget _buildRoommateCompatibilityCard(HgColors hg) {
    final roommates = _getRoommatesForSelectedBed();

    if (roommates.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: hg.vacantSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: hg.vacantBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.bed_outlined, color: hg.vacant, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Fresh room allotment — no other roommates in this room yet.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.ink),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hg.brandSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hg.brand.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.group_rounded, color: hg.brand, size: 18),
              const SizedBox(width: 6),
              Text(
                'Current Roommates (${roommates.length})',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: hg.brand),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...roommates.map((rm) {
            final name = rm['name'] as String;
            final workplace = rm['workplace'] as String;
            final bedLabel = rm['bed_label'] as String;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: hg.brand,
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'R',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$name (Bed $bedLabel)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.ink),
                        ),
                        if (workplace.isNotEmpty)
                          Text(
                            workplace,
                            style: TextStyle(fontSize: 11, color: hg.inkSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _AdmissionStepPill extends StatelessWidget {
  final String index;
  final String label;
  final bool active;

  const _AdmissionStepPill({
    required this.index,
    required this.label,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: active ? hg.brand : hg.surfaceTonal,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: active ? hg.brand : hg.border),
          ),
          alignment: Alignment.center,
          child: Text(
            index,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active ? hg.onBrand : hg.inkMuted,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            color: active ? hg.ink : hg.inkMuted,
          ),
        ),
      ],
    );
  }
}
