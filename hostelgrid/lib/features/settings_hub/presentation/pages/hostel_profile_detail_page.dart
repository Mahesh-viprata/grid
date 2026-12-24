import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/indian_states.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/form_helpers.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../../../../core/widgets/phone_form_field.dart';
import '../bloc/settings_bloc.dart';
import '../../domain/entities/property.dart';

class HostelProfileDetailPage extends StatelessWidget {
  const HostelProfileDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<SettingsBloc>(context, listen: false);
      return const _HostelProfileDetailView();
    } catch (_) {
      return BlocProvider<SettingsBloc>.value(
        value: sl<SettingsBloc>()..add(const LoadSettings()),
        child: const _HostelProfileDetailView(),
      );
    }
  }
}

class _HostelProfileDetailView extends StatefulWidget {
  const _HostelProfileDetailView();

  @override
  State<_HostelProfileDetailView> createState() => _HostelProfileDetailViewState();
}

class _HostelProfileDetailViewState extends State<_HostelProfileDetailView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _upiController;
  late final TextEditingController _depositController;

  late final TextEditingController _addressController;
  late final TextEditingController _locationController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _pincodeController;
  late final FocusNode _stateFocusNode;
  double? _latitude;
  double? _longitude;
  bool _isDetectingLocation = false;

  String _propertyId = 'prop_1';
  Property? _currentProperty;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _upiController = TextEditingController();
    _depositController = TextEditingController();
    _addressController = TextEditingController();
    _locationController = TextEditingController();
    _cityController = TextEditingController();
    _stateController = TextEditingController();
    _pincodeController = TextEditingController();
    _stateFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _depositController.dispose();
    _addressController.dispose();
    _locationController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _stateFocusNode.dispose();
    super.dispose();
  }

  void _populateFromProperty(Property p) {
    _currentProperty = p;
    _propertyId = p.id;
    _nameController.text = p.name;
    _phoneController.text = p.phone;
    _upiController.text = p.upiId;

    _addressController.text = p.address;
    _locationController.text = p.location;
    _cityController.text = p.city;
    _stateController.text = p.state;
    _pincodeController.text = p.pincode;
    _latitude = p.latitude;
    _longitude = p.longitude;

    if (sl.isRegistered<SharedPrefsService>()) {
      final savedDep = sl<SharedPrefsService>().getString('default_security_deposit');
      if (savedDep != null && savedDep.isNotEmpty) {
        _depositController.text = (double.tryParse(savedDep)?.toInt().toString()) ?? '5000';
      } else {
        _depositController.text = '5000';
      }
    } else {
      _depositController.text = '5000';
    }

    _isInitialized = true;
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
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Expanded(child: Text('Location & Address auto-filled from GPS successfully!')),
                ],
              ),
              backgroundColor: AppColors.secondary,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.errorMessage ?? 'Coordinates captured.'),
              backgroundColor: AppColors.amberDues,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.errorMessage ?? 'Unable to detect location. Please type manually.'),
            backgroundColor: AppColors.roseNotice,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location error: $e'),
            backgroundColor: AppColors.roseNotice,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingLocation = false);
      }
    }
  }

  void _saveProfile() {
    if (_formKey.currentState?.validate() ?? false) {
      final deposit = double.tryParse(_depositController.text.trim()) ?? 5000.0;
      if (sl.isRegistered<SharedPrefsService>()) {
        sl<SharedPrefsService>().setString('default_security_deposit', deposit.toString());
      }

      final updated = Property(
        id: _propertyId,
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        upiId: _upiController.text.trim(),
        reminderWindowDays: _currentProperty?.reminderWindowDays ?? 4,
        graceDays: _currentProperty?.graceDays ?? 3,
        dailyLateFine: _currentProperty?.dailyLateFine ?? 50.0,
        noticePeriodDays: _currentProperty?.noticePeriodDays ?? 15,
        maxUnpaidDays: _currentProperty?.maxUnpaidDays ?? 15,
        houseRules: _currentProperty?.houseRules ?? '',
        address: _addressController.text.trim(),
        location: _locationController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        pincode: _pincodeController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
      );

      context.read<SettingsBloc>().add(UpdatePropertySettings(updated));
    } else {
      scrollToFirstFormError(_formKey.currentContext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: const Text('Hostel Profile'),
      ),
      body: BlocConsumer<SettingsBloc, SettingsState>(
        listener: (context, state) {
          if (state is SettingsLoaded && state.saveSuccessMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.saveSuccessMessage!),
                backgroundColor: hg.vacant,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is SettingsLoading) {
            return Center(child: CircularProgressIndicator(color: hg.brand));
          } else if (state is SettingsLoaded) {
            if (!_isInitialized) {
              _populateFromProperty(state.property);
            }

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                32 + MediaQuery.of(context).padding.bottom,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Card 1: Identity & Contact
                    HgSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.business_rounded, color: hg.brand, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Property Identity & Contact',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: hg.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Property Name
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Hostel / PG Name *',
                              hintText: 'e.g. Sunrise Luxury PG',
                              prefixIcon: Icon(Icons.home_work_outlined),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Property name is required' : null,
                          ),
                          const SizedBox(height: 14),

                          // Contact Phone
                          PhoneFormField(
                            controller: _phoneController,
                            isRequired: true,
                            fieldName: 'Contact phone',
                            decoration: const InputDecoration(
                              labelText: 'Contact Mobile Number *',
                              hintText: 'e.g. 9876543210',
                              prefixIcon: Icon(Icons.phone_outlined),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 14),

                          // UPI ID
                          TextFormField(
                            controller: _upiController,
                            decoration: const InputDecoration(
                              labelText: 'UPI ID for Rent Collections QR *',
                              hintText: 'e.g. hostelgrid@okaxis',
                              prefixIcon: Icon(Icons.qr_code),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'UPI ID is required' : null,
                          ),
                          const SizedBox(height: 14),

                          // Standard Security Deposit
                          TextFormField(
                            controller: _depositController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: const InputDecoration(
                              labelText: 'Standard Security Deposit (₹) *',
                              hintText: 'e.g. 5000',
                              prefixText: '₹ ',
                              prefixIcon: Icon(Icons.security_outlined),
                              helperText: 'Baseline deposit pre-filled in walk-in admission forms.',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Security deposit is required';
                              final num = double.tryParse(v.trim());
                              if (num == null || num <= 0) return 'Must be a positive deposit';
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Card 2: Physical Address & Location
                    HgSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.location_on_rounded, color: hg.brand, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Hostel Address',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: hg.ink,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_latitude != null && _longitude != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: hg.vacantSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded, size: 12, color: hg.vacant),
                                      const SizedBox(width: 4),
                                      Text(
                                        'GPS: ${_latitude!.toStringAsFixed(2)}, ${_longitude!.toStringAsFixed(2)}',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: hg.vacant),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Physical address used for rent receipts, notices, and resident communication.',
                            style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                          ),
                          const SizedBox(height: 14),

                          // Auto-detect GPS button
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: const Key('profile_use_current_location_btn'),
                              onPressed: _isDetectingLocation ? null : _autoFillCurrentLocation,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: hg.brand,
                                side: BorderSide(color: hg.brand),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: _isDetectingLocation
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: hg.brand),
                                    )
                                  : const Icon(Icons.my_location_rounded, size: 18),
                              label: Text(
                                _isDetectingLocation ? 'Fetching Live Location...' : 'Fetch Live Location',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Address line (Building, Street, Door no)
                          TextFormField(
                            controller: _addressController,
                            decoration: const InputDecoration(
                              labelText: 'Building & Street Address *',
                              hintText: 'e.g. #14, 2nd Cross, Near Metro Station',
                              prefixIcon: Icon(Icons.signpost_outlined),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Street address is required' : null,
                          ),
                          const SizedBox(height: 14),

                          // Locality / Area
                          TextFormField(
                            controller: _locationController,
                            decoration: const InputDecoration(
                              labelText: 'Hostel Locality / Area *',
                              hintText: 'e.g. Marathahalli or Hitec City',
                              prefixIcon: Icon(Icons.place_outlined),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Hostel locality is required' : null,
                          ),
                          const SizedBox(height: 14),

                          // City & State Row
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // City
                              Expanded(
                                child: TextFormField(
                                  controller: _cityController,
                                  decoration: const InputDecoration(
                                    labelText: 'City *',
                                    hintText: 'e.g. Bengaluru',
                                    prefixIcon: Icon(Icons.location_city_outlined),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty) ? 'City required' : null,
                                ),
                              ),
                              const SizedBox(width: 12),

                              // State
                              Expanded(
                                child: RawAutocomplete<String>(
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
                                        prefixIcon: Icon(Icons.map_outlined),
                                      ),
                                    );
                                  },
                                  optionsViewBuilder: (context, onSelected, options) {
                                    final optHg = context.hg;
                                    return Align(
                                      alignment: Alignment.topLeft,
                                      child: Material(
                                        elevation: 4.0,
                                        color: optHg.surface,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          side: BorderSide(color: optHg.border),
                                        ),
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
                                                  child: Text(
                                                    option,
                                                    style: TextStyle(fontSize: 13, color: optHg.ink),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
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
                              prefixIcon: Icon(Icons.local_post_office_outlined),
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
                    const SizedBox(height: 22),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        key: const Key('save_hostel_profile_btn'),
                        onPressed: _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: hg.brand,
                          foregroundColor: hg.onBrand,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save Property Profile', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}
