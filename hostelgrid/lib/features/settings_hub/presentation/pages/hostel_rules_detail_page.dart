import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/vacating_policy.dart';
import '../../../../core/widgets/hg_modal_sheet.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../bloc/settings_bloc.dart';
import '../../data/models/property_model.dart';
import '../../domain/entities/property.dart';

class HostelRulesDetailPage extends StatelessWidget {
  const HostelRulesDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<SettingsBloc>(context, listen: false);
      return const _HostelRulesDetailView();
    } catch (_) {
      return BlocProvider<SettingsBloc>.value(
        value: sl<SettingsBloc>()..add(const LoadSettings()),
        child: const _HostelRulesDetailView(),
      );
    }
  }
}

class _HostelRulesDetailView extends StatefulWidget {
  const _HostelRulesDetailView();

  @override
  State<_HostelRulesDetailView> createState() => _HostelRulesDetailViewState();
}

class _HostelRulesDetailViewState extends State<_HostelRulesDetailView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _noticePeriodDaysController;

  List<Map<String, dynamic>> _rules = [];
  bool _isLoading = true;
  bool _isSaving = false;
  Property? _currentProperty;

  /// Whether this hostel enforces a vacating notice period at all. When off the
  /// stored notice period is 0 ("no notice period").
  bool _noticeEnabled = true;

  /// Number of days currently entered (falls back to the default when the
  /// field is empty/invalid while the notice period is on).
  int get _noticeDaysValue {
    if (!_noticeEnabled) return VacatingPolicy.noNotice;
    final v = int.tryParse(_noticePeriodDaysController.text.trim());
    return (v == null || v < 1) ? VacatingPolicy.defaultDays : v;
  }

  int get _activeRuleCount => VacatingPolicy.activeCount(_rules);

  final List<Map<String, dynamic>> _defaultPresets = [
    {
      'id': 'rule_cleanliness',
      'rule_key': 'cleanliness',
      'title': 'Cleanliness & Hygiene',
      'description': 'You have agreed to maintain cleanliness in rooms and shared areas, properly dispose of food waste, and conserve water and electricity.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_substance_ban',
      'rule_key': 'substance_ban',
      'title': 'Alcohol / Smoking / Substance',
      'description': 'You have agreed to zero tolerance for smoking, drinking alcohol, or consuming illegal substances anywhere inside the hostel premises.',
      'fine_amount': 0.0,
      'action_type': 'eviction',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_curfew_noise',
      'rule_key': 'curfew_noise',
      'title': 'Loud Music Post 10:30 PM',
      'description': 'You have agreed to observe quiet hours after 10:30 PM with no loud music, shouting, or corridor disturbance that disrupts sleep or study.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_linen_damage',
      'rule_key': 'linen_damage',
      'title': 'Linen / Property Damage',
      'description': 'You have agreed that any tear, burn, ink stain, or permanent damage to hostel mattresses, bedsheets, pillows, or furniture requires repair cost.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_overnight_guest',
      'rule_key': 'overnight_guest',
      'title': 'Unauthorized Overnight Guest',
      'description': 'You have agreed that friends or outside visitors are not permitted to stay overnight without prior warden pass and payment of guest stay charges.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_heater_stove',
      'rule_key': 'heater_stove',
      'title': 'Illegal High-Watt Heater / Stove',
      'description': 'You have agreed that cooking appliances, electric stoves, and high-wattage water immersion rods are strictly prohibited in bedrooms for fire safety.',
      'fine_amount': 0.0,
      'action_type': 'fine',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_physical_fight',
      'rule_key': 'physical_fight',
      'title': 'Physical Fight / Altercation',
      'description': 'You have agreed to zero tolerance for physical violence, abusive arguments, or harassment, resulting in immediate deposit forfeiture and eviction.',
      'fine_amount': 0.0,
      'action_type': 'eviction',
      'is_enabled': 1,
      'is_custom': 0,
    },
    {
      'id': 'rule_vacating_notice',
      'rule_key': 'vacating_notice',
      'title': '15-Day Vacating Notice',
      'description': 'You have agreed to serve at least 15 days written departure notice to qualify for full security deposit refund upon checkout.',
      'fine_amount': 0.0,
      'action_type': 'policy',
      'is_enabled': 1,
      'is_custom': 0,
    },
  ];

  @override
  void initState() {
    super.initState();
    _noticePeriodDaysController = TextEditingController(text: '15');
    _loadRulesData();
  }

  @override
  void dispose() {
    _noticePeriodDaysController.dispose();
    super.dispose();
  }

  Future<void> _loadRulesData() async {
    setState(() => _isLoading = true);
    try {
      final db = sl<DatabaseService>();
      final existingRules = await db.getHouseRules();

      if (existingRules.isNotEmpty) {
        _rules = existingRules.map((r) => Map<String, dynamic>.from(r)).toList();
      } else {
        _rules = _defaultPresets.map((r) => Map<String, dynamic>.from(r)).toList();
      }
      _applyNoticeDays(await db.getNoticePeriodDays());

      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      _rules = _defaultPresets.map((r) => Map<String, dynamic>.from(r)).toList();
      _syncPolicyRule();
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Loads [days] (0 = no notice period) into the form and keeps the
  /// vacating-notice rule in step with it.
  void _applyNoticeDays(int days) {
    final d = VacatingPolicy.normalize(days);
    _noticeEnabled = d > 0;
    _noticePeriodDaysController.text = (d > 0 ? d : VacatingPolicy.defaultDays).toString();
    _syncPolicyRule();
  }

  /// Rewrites the vacating-notice rule's wording from the entered days and ties
  /// its active state to the notice-period switch. Only active rules count
  /// towards the cap, so turning the notice period off frees one slot.
  void _syncPolicyRule() {
    final days = _noticeDaysValue;
    VacatingPolicy.applyToRules(_rules, days);
    for (final r in _rules) {
      if (VacatingPolicy.isPolicyRule(r)) r['is_enabled'] = _noticeEnabled ? 1 : 0;
    }
  }

  void _onNoticeDaysChanged() => setState(_syncPolicyRule);

  void _setNoticeEnabled(bool enabled) {
    if (enabled && !_noticeEnabled && _activeRuleCount >= VacatingPolicy.maxActiveRules) {
      _showLimitSnack();
      return;
    }
    setState(() {
      _noticeEnabled = enabled;
      final v = int.tryParse(_noticePeriodDaysController.text.trim());
      if (enabled && (v == null || v < 1)) {
        _noticePeriodDaysController.text = VacatingPolicy.defaultDays.toString();
      }
      _syncPolicyRule();
    });
  }

  void _toggleRule(Map<String, dynamic> rule, bool enable) {
    if (VacatingPolicy.isPolicyRule(rule)) {
      _setNoticeEnabled(enable);
      return;
    }
    if (enable && _activeRuleCount >= VacatingPolicy.maxActiveRules) {
      _showLimitSnack();
      return;
    }
    setState(() => rule['is_enabled'] = enable ? 1 : 0);
  }

  void _showLimitSnack() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Maximum 15 active House Rules reached. Turn off a rule to activate another.'),
        backgroundColor: AppColors.roseNotice,
      ),
    );
  }

  void _populateNoticePeriod(Property p) {
    _currentProperty = p;
    if (_isLoading) return;
    setState(() => _applyNoticeDays(p.noticePeriodDays));
  }

  Future<void> _saveRulesAndPolicy() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isSaving = true);
      try {
        final db = sl<DatabaseService>();
        final noticeDays = _noticeDaysValue;
        _syncPolicyRule();
        await db.saveHouseRules(_rules);
        if (!mounted) return;
        final houseRulesText = _rules
            .where(VacatingPolicy.isRuleEnabled)
            .map((r) => '${r['title']}: ${r['description']}')
            .join('\n');

        var base = _currentProperty;
        if (base == null) {
          final props = await db.getProperties();
          if (props.isNotEmpty) base = PropertyModel.fromMap(props.first);
        }
        if (base != null) {
          final updated = base.copyWith(
            noticePeriodDays: noticeDays,
            houseRules: houseRulesText,
          );
          if (!mounted) return;
          context.read<SettingsBloc>().add(UpdatePropertySettings(updated));
        }

        if (mounted) {
          setState(() => _isSaving = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('House Rules & Policies updated successfully.'),
              backgroundColor: context.hg.vacant,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isSaving = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error saving rules: $e'),
              backgroundColor: context.hg.danger,
            ),
          );
        }
      }
    }
  }

  void _showAddCustomRuleDialog() {
    // Only ACTIVE rules count towards the cap; switched-off rules don't.
    if (_activeRuleCount >= VacatingPolicy.maxActiveRules) {
      _showLimitSnack();
      return;
    }

    final titleController = TextEditingController();
    final keyController = TextEditingController();
    final descController = TextEditingController();
    final fineController = TextEditingController();
    final modalFormKey = GlobalKey<FormState>();

    showHgModalSheet(
      context: context,
      builder: (ctx) {
        final hg = ctx.hg;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Form(
            key: modalFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Add Custom House Rule',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: hg.ink),
                    ),
                    Text(
                      '$_activeRuleCount/15 Active',
                      style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Rule Title *',
                    hintText: 'e.g. Quiet Study Hours',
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
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: hg.brand, foregroundColor: hg.onBrand),
                    onPressed: () {
                      if (modalFormKey.currentState?.validate() ?? false) {
                        final key = keyController.text.trim();
                        if (_rules.any((r) => r['rule_key'] == key)) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('A rule with key "$key" already exists.'),
                              backgroundColor: hg.danger,
                            ),
                          );
                          return;
                        }
                        setState(() {
                          _rules.add({
                            'id': 'rule_${DateTime.now().millisecondsSinceEpoch}',
                            'rule_key': key,
                            'title': titleController.text.trim(),
                            'description': descController.text.trim(),
                            'fine_amount': double.tryParse(fineController.text.trim()) ?? 0.0,
                            'action_type': 'fine',
                            'is_enabled': 1,
                            'is_custom': 1,
                          });
                        });
                        Navigator.pop(ctx);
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

  void _showEditRuleDialog(Map<String, dynamic> rule) {
    final titleController = TextEditingController(text: rule['title'] as String);
    final descController = TextEditingController(text: rule['description'] as String);
    final fineController = TextEditingController(
      text: ((rule['fine_amount'] as num?)?.toDouble() ?? 0.0).toInt().toString(),
    );
    final modalFormKey = GlobalKey<FormState>();

    showHgModalSheet(
      context: context,
      builder: (ctx) {
        final hg = ctx.hg;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Form(
            key: modalFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Edit Rule: ${rule['title']}',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: hg.ink),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: hg.surfaceTonal,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: hg.border),
                      ),
                      child: Text(
                        rule['rule_key'] as String,
                        style: TextStyle(fontSize: 10, color: hg.inkSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Rule Title *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter rule title' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: descController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Agreement Clause *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter description' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: fineController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Penalty Fine Amount (₹) (Optional)',
                    hintText: '0 for no fine',
                    prefixText: '₹ ',
                    helperText: 'Optional: leave 0 if hostel does not charge fines',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: hg.brand, foregroundColor: hg.onBrand),
                    onPressed: () {
                      if (modalFormKey.currentState?.validate() ?? false) {
                        setState(() {
                          rule['title'] = titleController.text.trim();
                          rule['description'] = descController.text.trim();
                          rule['fine_amount'] = double.tryParse(fineController.text.trim()) ?? 0.0;
                        });
                        Navigator.pop(ctx);
                      }
                    },
                    child: const Text('Update Rule'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _removeRule(String id) async {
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
        _rules.removeWhere((r) => r['id'] == id);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Custom rule removed'),
            backgroundColor: AppColors.roseNotice,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final activeCount = _activeRuleCount;
    final noticeDays = _noticeDaysValue;
    final atLimit = activeCount >= VacatingPolicy.maxActiveRules;

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: const Text('Hostel Rules & Policies'),
      ),
      body: BlocListener<SettingsBloc, SettingsState>(
        listener: (context, state) {
          if (state is SettingsLoaded) {
            _populateNoticePeriod(state.property);
          }
        },
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: hg.brand))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Notice Period Card
                      HgSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.timelapse_rounded, color: hg.brand, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _noticeEnabled
                                        ? '${VacatingPolicy.dayLabel(noticeDays)} Vacating Notice Policy'
                                        : 'Vacating Notice Policy',
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: hg.ink),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Material(
                              type: MaterialType.transparency,
                              child: SwitchListTile.adaptive(
                                key: const ValueKey('notice_period_switch'),
                                contentPadding: EdgeInsets.zero,
                                activeThumbColor: hg.onBrand,
                                activeTrackColor: hg.brand,
                                title: Text(
                                  'Require a vacating notice period',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: hg.ink),
                                ),
                                subtitle: Text(
                                  _noticeEnabled
                                      ? 'Residents must serve a minimum notice before leaving.'
                                      : 'No fixed notice period — residents can vacate any time.',
                                  style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                                ),
                                value: _noticeEnabled,
                                onChanged: _setNoticeEnabled,
                              ),
                            ),
                            if (_noticeEnabled) ...[
                              const SizedBox(height: 8),
                              TextFormField(
                                key: const ValueKey('notice_period_days_field'),
                                controller: _noticePeriodDaysController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                onChanged: (_) => _onNoticeDaysChanged(),
                                decoration: const InputDecoration(
                                  labelText: 'Required Notice Period (Days) *',
                                  hintText: 'e.g. 10',
                                  prefixIcon: Icon(Icons.calendar_today_rounded),
                                  suffixText: 'Days Notice',
                                  helperText: 'Residents serving this minimum notice qualify for full security deposit refund.',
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
                                      hg: hg,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // House Rules Suite
                      HgSurfaceCard(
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
                                    Icon(Icons.gavel_rounded, color: hg.brand, size: 20),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'House Rules & Agreement Clauses',
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: hg.ink),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: hg.advanceHoldSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$activeCount/${VacatingPolicy.maxActiveRules} Active',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.advanceHold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Configure key-value agreement clauses presented during resident intake and incident logging. Tap edit icon to customize clauses.',
                              style: TextStyle(fontSize: 12, color: hg.inkSecondary),
                            ),
                            const SizedBox(height: 14),

                            ..._rules.map((rule) {
                              final id = rule['id'] as String;
                              final key = rule['rule_key'] as String;
                              final title = rule['title'] as String;
                              final desc = rule['description'] as String;
                              final fine = ((rule['fine_amount'] as num?)?.toDouble() ?? 0.0);
                              final isEnabled = (rule['is_enabled'] == 1 || rule['is_enabled'] == true);
                              final isCustom = (rule['is_custom'] == 1 || rule['is_custom'] == true);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isEnabled ? hg.surface : hg.surfaceTonal,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isEnabled ? hg.brand.withAlpha(110) : hg.border,
                                    width: isEnabled ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Checkbox(
                                      value: isEnabled,
                                      activeColor: hg.brand,
                                      onChanged: (v) => _toggleRule(rule, v == true),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            alignment: WrapAlignment.spaceBetween,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              Text(
                                                title,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: isEnabled ? hg.ink : hg.inkMuted,
                                                ),
                                              ),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (fine > 0) ...[
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: hg.vacatingSoft,
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        '₹${fine.toInt()} Fine',
                                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.vacating),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                  ],
                                                  if (!VacatingPolicy.isPolicyRule(rule))
                                                    IconButton(
                                                      icon: Icon(Icons.edit_outlined, size: 18, color: hg.brand),
                                                      onPressed: () => _showEditRuleDialog(rule),
                                                      tooltip: 'Edit clause & fine',
                                                      padding: const EdgeInsets.all(4),
                                                      constraints: const BoxConstraints(),
                                                    ),
                                                  if (isCustom) ...[
                                                    const SizedBox(width: 2),
                                                    IconButton(
                                                      icon: Icon(Icons.delete_outline_rounded, size: 18, color: hg.danger),
                                                      onPressed: () => _removeRule(id),
                                                      tooltip: 'Delete custom rule',
                                                      padding: const EdgeInsets.all(4),
                                                      constraints: const BoxConstraints(),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: hg.surfaceTonal,
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: hg.border),
                                            ),
                                            child: Text(
                                              key,
                                              style: TextStyle(fontSize: 10, color: hg.inkSecondary),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            desc,
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.4,
                                              color: isEnabled ? hg.inkSecondary : hg.inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 10),

                            if (!atLimit)
                              OutlinedButton.icon(
                                onPressed: _showAddCustomRuleDialog,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: hg.brand,
                                  side: BorderSide(color: hg.brand),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  minimumSize: const Size(double.infinity, 44),
                                ),
                                icon: Icon(Icons.add_circle_outline_rounded, size: 18, color: hg.brand),
                                label: Text(
                                  'Add Custom House Rule ($activeCount/${VacatingPolicy.maxActiveRules} active)',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: hg.vacatingSoft,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: hg.vacating.withAlpha(80)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded, color: hg.vacating, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Maximum 15 active House Rules reached. Turn off a rule to add or activate another.',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hg.ink),
                                      ),
                                    ),
                                  ],
                                ),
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
                          onPressed: _isSaving ? null : _saveRulesAndPolicy,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: hg.brand,
                            foregroundColor: hg.onBrand,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.save_rounded),
                          label: Text(
                            _isSaving ? 'Saving...' : 'Save Policies & Rules',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildNoticeQuickChip({
    required int days,
    required bool isSelected,
    required HgColors hg,
  }) {
    return ChoiceChip(
      key: ValueKey('notice_quick_$days'),
      showCheckmark: false,
      label: Text('$days days'),
      selected: isSelected,
      selectedColor: hg.brand,
      backgroundColor: hg.surfaceTonal,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: isSelected ? hg.onBrand : hg.ink,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        fontSize: 12,
      ),
      side: BorderSide(color: isSelected ? hg.brand : hg.border),
      onSelected: (_) {
        _noticePeriodDaysController.text = days.toString();
        _onNoticeDaysChanged();
      },
    );
  }
}

