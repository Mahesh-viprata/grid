import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_surface_card.dart';
import '../bloc/settings_bloc.dart';
import '../../domain/entities/property.dart';

class DueAutomationDetailPage extends StatelessWidget {
  const DueAutomationDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      BlocProvider.of<SettingsBloc>(context, listen: false);
      return const _DueAutomationDetailView();
    } catch (_) {
      return BlocProvider<SettingsBloc>.value(
        value: sl<SettingsBloc>()..add(const LoadSettings()),
        child: const _DueAutomationDetailView(),
      );
    }
  }
}

class _DueAutomationDetailView extends StatefulWidget {
  const _DueAutomationDetailView();

  @override
  State<_DueAutomationDetailView> createState() =>
      _DueAutomationDetailViewState();
}

class _DueAutomationDetailViewState extends State<_DueAutomationDetailView> {
  int _reminderWindow = 4;
  int _graceDays = 3;
  double _lateFine = 50.0;
  int _maxUnpaidDays = 15;
  Property? _currentProperty;
  bool _isInitialized = false;

  void _populateFromProperty(Property p) {
    _currentProperty = p;
    _reminderWindow = p.reminderWindowDays.clamp(1, 7);
    _graceDays = p.graceDays.clamp(0, 7);
    _lateFine = p.dailyLateFine;
    _maxUnpaidDays = p.maxUnpaidDays.clamp(5, 60);
    _isInitialized = true;
  }

  void _saveAutomationRules() {
    if (_currentProperty != null) {
      final updated = _currentProperty!.copyWith(
        reminderWindowDays: _reminderWindow,
        graceDays: _graceDays,
        dailyLateFine: _lateFine,
        maxUnpaidDays: _maxUnpaidDays,
      );
      context.read<SettingsBloc>().add(UpdatePropertySettings(updated));
    }
  }

  String _ordinal(int day) {
    if (day <= 0) return 'End of prev month';
    final mod100 = day % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${day}th';
    switch (day % 10) {
      case 1:
        return '${day}st';
      case 2:
        return '${day}nd';
      case 3:
        return '${day}rd';
      default:
        return '${day}th';
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(title: const Text('Due Automation & Late Fines')),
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HgSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            HgDuotoneBadge(
                              icon: HgIcons.clockCountdownDuotone,
                              color: hg.vacating,
                              background: hg.vacatingSoft,
                              size: 44,
                              iconSize: 22,
                              radius: 13,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rent Reminder Horizon',
                                    style: AppTheme.display(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: hg.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Triggers pre-due alerts via WhatsApp before the due date',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: hg.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        _buildReminderSelector(hg),
                        const SizedBox(height: 16),
                        Divider(color: hg.border, height: 1),
                        const SizedBox(height: 16),

                        _buildGracePeriodSelector(hg),
                        const SizedBox(height: 16),
                        Divider(color: hg.border, height: 1),
                        const SizedBox(height: 16),

                        _buildLateFineSelector(hg),
                        const SizedBox(height: 16),
                        Divider(color: hg.border, height: 1),
                        const SizedBox(height: 16),

                        _buildMaxUnpaidStaySelector(hg),
                        const SizedBox(height: 18),

                        _buildTimelinePreview(hg),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _saveAutomationRules,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hg.brand,
                        foregroundColor: hg.onBrand,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.save_rounded),
                      label: const Text(
                        'Save Automation Rules',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildReminderSelector(HgColors hg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Pre-Due Reminder Window',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: hg.ink,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hg.vacatingSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$_reminderWindow Days Prior',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hg.vacating,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Prepares 1-tap WhatsApp payment reminders and alerts you before the rent due date.',
          style: TextStyle(fontSize: 12, color: hg.inkSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPresetChip(
              hg,
              '2 Days',
              2,
              _reminderWindow,
              (v) => setState(() => _reminderWindow = v),
            ),
            _buildPresetChip(
              hg,
              '3 Days ★',
              3,
              _reminderWindow,
              (v) => setState(() => _reminderWindow = v),
            ),
            _buildPresetChip(
              hg,
              '4 Days',
              4,
              _reminderWindow,
              (v) => setState(() => _reminderWindow = v),
            ),
            _buildPresetChip(
              hg,
              '7 Days',
              7,
              _reminderWindow,
              (v) => setState(() => _reminderWindow = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGracePeriodSelector(HgColors hg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Grace Period Window',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: hg.ink,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hg.brandSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$_graceDays Days Grace',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hg.brand,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPresetChip(
              hg,
              '0 Days',
              0,
              _graceDays,
              (v) => setState(() => _graceDays = v),
            ),
            _buildPresetChip(
              hg,
              '2 Days',
              2,
              _graceDays,
              (v) => setState(() => _graceDays = v),
            ),
            _buildPresetChip(
              hg,
              '3 Days ★',
              3,
              _graceDays,
              (v) => setState(() => _graceDays = v),
            ),
            _buildPresetChip(
              hg,
              '5 Days',
              5,
              _graceDays,
              (v) => setState(() => _graceDays = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLateFineSelector(HgColors hg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Daily Late Fine Penalty',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: hg.ink,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hg.dangerSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '₹${_lateFine.toInt()} / Day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hg.danger,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPresetChipDouble(
              hg,
              'No Fine',
              0.0,
              _lateFine,
              (v) => setState(() => _lateFine = v),
            ),
            _buildPresetChipDouble(
              hg,
              '₹50/d ★',
              50.0,
              _lateFine,
              (v) => setState(() => _lateFine = v),
            ),
            _buildPresetChipDouble(
              hg,
              '₹100/d',
              100.0,
              _lateFine,
              (v) => setState(() => _lateFine = v),
            ),
            _buildPresetChipDouble(
              hg,
              '₹200/d',
              200.0,
              _lateFine,
              (v) => setState(() => _lateFine = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPresetChip(
    HgColors hg,
    String label,
    int val,
    int current,
    Function(int) onSelect,
  ) {
    final isSelected = val == current;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      selected: isSelected,
      selectedColor: hg.brand,
      backgroundColor: hg.surface,
      shape: const StadiumBorder(),
      side: BorderSide(color: isSelected ? hg.brand : hg.border),
      labelStyle: TextStyle(
        color: isSelected ? hg.onBrand : hg.ink,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => onSelect(val),
    );
  }

  Widget _buildPresetChipDouble(
    HgColors hg,
    String label,
    double val,
    double current,
    Function(double) onSelect,
  ) {
    final isSelected = (val - current).abs() < 0.1;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      selected: isSelected,
      selectedColor: hg.danger,
      backgroundColor: hg.surface,
      shape: const StadiumBorder(),
      side: BorderSide(color: isSelected ? hg.danger : hg.border),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : hg.ink,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => onSelect(val),
    );
  }

  Widget _buildMaxUnpaidStaySelector(HgColors hg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              'Max Unpaid Stay Allowed (Eviction Guard)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: hg.ink,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hg.dangerSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$_maxUnpaidDays Days Limit',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hg.danger,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Flag residents whose overdue rent exceeds this threshold or exceeds their security deposit.',
          style: TextStyle(fontSize: 12, color: hg.inkSecondary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildPresetChip(
              hg,
              '7 Days',
              7,
              _maxUnpaidDays,
              (v) => setState(() => _maxUnpaidDays = v),
            ),
            _buildPresetChip(
              hg,
              '10 Days',
              10,
              _maxUnpaidDays,
              (v) => setState(() => _maxUnpaidDays = v),
            ),
            _buildPresetChip(
              hg,
              '15 Days ★',
              15,
              _maxUnpaidDays,
              (v) => setState(() => _maxUnpaidDays = v),
            ),
            _buildPresetChip(
              hg,
              '21 Days',
              21,
              _maxUnpaidDays,
              (v) => setState(() => _maxUnpaidDays = v),
            ),
            _buildPresetChip(
              hg,
              '30 Days',
              30,
              _maxUnpaidDays,
              (v) => setState(() => _maxUnpaidDays = v),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimelinePreview(HgColors hg) {
    // Use 10th of the month so even a 7-day pre-due window stays positive (3rd -> 10th -> grace -> fine -> breach)
    const sampleDueDay = 10;
    final alertStartDay = (sampleDueDay - _reminderWindow).clamp(1, 28);
    final graceEndDay = sampleDueDay + _graceDays;
    final fineStartDay = graceEndDay + 1;
    final breachDay = (sampleDueDay + _maxUnpaidDays).clamp(fineStartDay + 1, 31);

    final steps = [
      (_ordinal(alertStartDay), '1-Tap WhatsApp reminder ready to send', hg.vacant),
      (_ordinal(sampleDueDay), 'Official due date (Due badge active)', hg.brand),
      ('${_ordinal(sampleDueDay)} – ${_ordinal(graceEndDay)}', 'Grace period ($_graceDays days allowed)', hg.warning),
      (_ordinal(fineStartDay), 'Late fine starts (+₹${_lateFine.toInt()}/day)', hg.danger),
      (_ordinal(breachDay), 'Max unpaid stay breached ($_maxUnpaidDays days)', hg.danger),
    ];

    // Proportional segment weights for the animated 30-day calendar ruler
    final remFlex = _reminderWindow.clamp(1, 10);
    final graceFlex = (_graceDays > 0 ? _graceDays : 1).clamp(1, 10);
    final fineFlex = (_maxUnpaidDays - _graceDays).clamp(2, 25);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hg.surfaceTonal,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hg.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(HgIcons.clock, color: hg.brand, size: 17),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Live Automation Timeline (Rent due on ${_ordinal(sampleDueDay)})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),

          // Creative Animated 30-Day Horizontal Calendar Ruler Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 9,
              child: Row(
                children: [
                  Expanded(
                    flex: remFlex,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      color: hg.vacant,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: graceFlex,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      color: hg.warning,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    flex: fineFlex,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      color: hg.danger,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Remind ${_ordinal(alertStartDay)}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: hg.vacant),
                ),
                Text(
                  'Due ${_ordinal(sampleDueDay)}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: hg.brand),
                ),
                Text(
                  'Fine ${_ordinal(fineStartDay)}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: hg.warning),
                ),
                Text(
                  'Breach ${_ordinal(breachDay)}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: hg.danger),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: steps[i].$3,
                        shape: BoxShape.circle,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Container(
                        width: 1.5,
                        height: 22,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        color: hg.borderStrong,
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 8 : 0),
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          height: 1.4,
                          color: hg.inkSecondary,
                        ),
                        children: [
                          TextSpan(
                            text: '${steps[i].$1}: ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: hg.ink,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                          TextSpan(text: steps[i].$2),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
