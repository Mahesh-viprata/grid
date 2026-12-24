import 'package:flutter/material.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_surface_card.dart';

class WhatsAppTemplatesDetailPage extends StatefulWidget {
  const WhatsAppTemplatesDetailPage({super.key});

  @override
  State<WhatsAppTemplatesDetailPage> createState() =>
      _WhatsAppTemplatesDetailPageState();
}

class _WhatsAppTemplatesDetailPageState
    extends State<WhatsAppTemplatesDetailPage> {
  final _dueReminderController = TextEditingController();
  final _overdueController = TextEditingController();
  final _receiptController = TextEditingController();
  final _vacatingController = TextEditingController();

  String _selectedTemplate = 'Pre-Due Reminder';

  @override
  void initState() {
    super.initState();
    try {
      final waService = sl<WhatsAppService>();
      _dueReminderController.text = waService.dueTemplate;
      _overdueController.text = waService.overdueTemplate;
      _receiptController.text = waService.receiptTemplate;
      _vacatingController.text = waService.vacatingTemplate;
    } catch (_) {
      _dueReminderController.text =
          'Hello {tenant_name}, your rent of ₹{amount} for Room {room_number} is due on {due_date}. Please pay to UPI: {upi_id}. Thank you!';
      _overdueController.text =
          'Urgent: Hello {tenant_name}, your rent of ₹{amount} is past due date {due_date}. A daily late fine of ₹50/day is applicable. Pay to: {upi_id}.';
      _receiptController.text =
          'Payment Received: Thank you {tenant_name}! We have received your rent payment of ₹{amount} for Room {room_number}. Receipt generated successfully.';
      _vacatingController.text =
          'Notice Acknowledged: Hello {tenant_name}, your vacating notice for Room {room_number} has been recorded. Deposit settlement scheduled on departure.';
    }
  }

  @override
  void dispose() {
    _dueReminderController.dispose();
    _overdueController.dispose();
    _receiptController.dispose();
    _vacatingController.dispose();
    super.dispose();
  }

  Future<void> _saveTemplates() async {
    try {
      final waService = sl<WhatsAppService>();
      await waService.saveTemplate(
        WhatsAppService.keyPrefDue,
        _dueReminderController.text,
      );
      await waService.saveTemplate(
        WhatsAppService.keyPrefOverdue,
        _overdueController.text,
      );
      await waService.saveTemplate(
        WhatsAppService.keyPrefReceipt,
        _receiptController.text,
      );
      await waService.saveTemplate(
        WhatsAppService.keyPrefVacating,
        _vacatingController.text,
      );
    } catch (_) {}

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('WhatsApp reminder templates saved.'),
          backgroundColor: context.hg.vacant,
        ),
      );
    }
  }

  TextEditingController get _activeController {
    switch (_selectedTemplate) {
      case 'Overdue Alert':
        return _overdueController;
      case 'Payment Receipt':
        return _receiptController;
      case 'Vacating Notice':
        return _vacatingController;
      default:
        return _dueReminderController;
    }
  }

  String get _activePreview {
    return _activeController.text
        .replaceAll('{tenant_name}', 'Rahul Sharma')
        .replaceAll('{amount}', '6,500')
        .replaceAll('{room_number}', '101')
        .replaceAll('{bed_label}', '101-A')
        .replaceAll('{due_date}', '05-Oct-2026')
        .replaceAll('{upi_id}', 'yourname@upi')
        .replaceAll('{hostel_name}', 'Sunrise Luxury PG');
  }

  void _insertToken(String token) {
    final text = _activeController.text;
    final selection = _activeController.selection;
    if (selection.isValid && selection.start >= 0) {
      final newText = text.replaceRange(selection.start, selection.end, token);
      _activeController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: selection.start + token.length,
        ),
      );
    } else {
      _activeController.text = '$text $token';
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(title: const Text('WhatsApp Reminder Templates')),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          32 + MediaQuery.of(context).padding.bottom,
        ),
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
                        icon: HgIcons.whatsappDuotone,
                        color: hg.vacant,
                        background: hg.vacantSoft,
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
                              'Customizable WhatsApp Triggers',
                              style: AppTheme.display(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: hg.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Dispatched directly via native WhatsApp intent',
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

                  Text(
                    'Select Template to Customize',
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
                    children: [
                      _buildTabChip(hg, 'Pre-Due Reminder'),
                      _buildTabChip(hg, 'Overdue Alert'),
                      _buildTabChip(hg, 'Payment Receipt'),
                      _buildTabChip(hg, 'Vacating Notice'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Insert Dynamic Variables',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: hg.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildTokenChip(hg, '{tenant_name}'),
                      _buildTokenChip(hg, '{amount}'),
                      _buildTokenChip(hg, '{room_number}'),
                      _buildTokenChip(hg, '{bed_label}'),
                      _buildTokenChip(hg, '{due_date}'),
                      _buildTokenChip(hg, '{upi_id}'),
                      _buildTokenChip(hg, '{hostel_name}'),
                    ],
                  ),
                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _activeController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: '$_selectedTemplate Message Body',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),

                  // Authentic WhatsApp Chat Bubble Live Preview
                  Container(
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
                            Icon(HgIcons.whatsapp, size: 15, color: hg.vacant),
                            const SizedBox(width: 6),
                            Text(
                              'Live WhatsApp Preview',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: hg.vacant,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Tap Send to confirm',
                              style: TextStyle(fontSize: 11, color: hg.inkMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                          decoration: BoxDecoration(
                            color: hg.isDark
                                ? const Color(0xFF0A3A2C)
                                : const Color(0xFFDCF8C6),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(14),
                              topRight: Radius.circular(4),
                              bottomLeft: Radius.circular(14),
                              bottomRight: Radius.circular(14),
                            ),
                            border: Border.all(
                              color: hg.isDark
                                  ? const Color(0xFF155742)
                                  : const Color(0xFFBCE6A0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _activePreview,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: hg.isDark ? hg.ink : const Color(0xFF111B21),
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    '09:41 AM',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: hg.isDark
                                          ? hg.inkMuted
                                          : const Color(0xFF536B78),
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.done_all_rounded,
                                    size: 14,
                                    color: Color(0xFF34B7F1),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _saveTemplates,
                style: ElevatedButton.styleFrom(
                  backgroundColor: hg.brand,
                  foregroundColor: hg.onBrand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.save_rounded),
                label: const Text(
                  'Save WhatsApp Templates',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabChip(HgColors hg, String title) {
    final isSelected = _selectedTemplate == title;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(title),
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
      onSelected: (_) => setState(() => _selectedTemplate = title),
    );
  }

  Widget _buildTokenChip(HgColors hg, String token) {
    return ActionChip(
      label: Text(
        token,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: hg.brand,
        ),
      ),
      backgroundColor: hg.brandSoft,
      side: BorderSide(color: hg.brand.withAlpha(60)),
      onPressed: () => _insertToken(token),
    );
  }
}
