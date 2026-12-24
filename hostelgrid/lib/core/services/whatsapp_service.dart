import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/phone_normalizer.dart';
import '../utils/whatsapp_template_engine.dart';
import 'shared_prefs_service.dart';
import '../theme/app_colors.dart';

class WhatsAppService {
  final SharedPrefsService _prefs;

  WhatsAppService(this._prefs);

  static const String keyPrefDue = 'whatsapp_template_due';
  static const String keyPrefOverdue = 'whatsapp_template_overdue';
  static const String keyPrefReceipt = 'whatsapp_template_receipt';
  static const String keyPrefVacating = 'whatsapp_template_vacating';
  static const String keyPrefComplaint = 'whatsapp_template_complaint';

  String get dueTemplate =>
      _prefs.getString(keyPrefDue) ?? WhatsAppTemplateEngine.defaultDueReminder;

  String get overdueTemplate =>
      _prefs.getString(keyPrefOverdue) ?? WhatsAppTemplateEngine.defaultOverdueAlert;

  String get receiptTemplate =>
      _prefs.getString(keyPrefReceipt) ?? WhatsAppTemplateEngine.defaultReceipt;

  String get vacatingTemplate =>
      _prefs.getString(keyPrefVacating) ?? WhatsAppTemplateEngine.defaultVacatingNotice;

  String get complaintTemplate =>
      _prefs.getString(keyPrefComplaint) ?? WhatsAppTemplateEngine.defaultComplaintUpdate;

  Future<void> saveTemplate(String key, String template) async {
    await _prefs.setString(key, template);
  }

  /// 1-Tap direct WhatsApp dispatch to the resident's mobile number.
  /// Launches native WhatsApp with message pre-filled in chat input.
  Future<bool> sendDirect({
    required String? rawPhone,
    required String message,
    BuildContext? context,
  }) async {
    final cleanPhone = PhoneNormalizer.normalize(rawPhone);

    if (cleanPhone.isEmpty) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Resident does not have a valid mobile number.'),
            backgroundColor: AppColors.roseNotice,
          ),
        );
      }
      return false;
    }

    final encodedMessage = Uri.encodeComponent(message);

    // Primary route: Native app deep-link
    final nativeUri = Uri.parse('whatsapp://send?phone=$cleanPhone&text=$encodedMessage');
    try {
      if (await canLaunchUrl(nativeUri)) {
        final launched = await launchUrl(nativeUri, mode: LaunchMode.externalApplication);
        if (launched) return true;
      }
    } catch (_) {
      // Fall through to universal web fallback
    }

    // Secondary route: wa.me universal HTTPS link
    final webUri = Uri.parse('https://wa.me/$cleanPhone?text=$encodedMessage');
    try {
      if (await canLaunchUrl(webUri)) {
        final launched = await launchUrl(webUri, mode: LaunchMode.externalApplication);
        if (launched) return true;
      }
    } catch (_) {
      // Fall through to error dialog
    }

    // Tertiary fallback: Show user dialog with option to copy message
    if (context != null && context.mounted) {
      _showFallbackDialog(context, message, cleanPhone);
    }
    return false;
  }

  /// Opens WhatsApp chat picker with [message] pre-filled (no recipient phone required).
  /// Owner/warden picks the chat and presses Send — never sends automatically.
  Future<bool> shareText({
    required String message,
    BuildContext? context,
  }) async {
    final encoded = Uri.encodeComponent(message);
    final nativeUri = Uri.parse('whatsapp://send?text=$encoded');
    try {
      if (await canLaunchUrl(nativeUri)) {
        final launched =
            await launchUrl(nativeUri, mode: LaunchMode.externalApplication);
        if (launched) return true;
      }
    } catch (_) {}

    final webUri = Uri.parse('https://wa.me/?text=$encoded');
    try {
      if (await canLaunchUrl(webUri)) {
        final launched =
            await launchUrl(webUri, mode: LaunchMode.externalApplication);
        if (launched) return true;
      }
    } catch (_) {}

    await Clipboard.setData(ClipboardData(text: message));
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Copied message — paste into WhatsApp to send'),
          backgroundColor: context.hg.brand,
        ),
      );
    }
    return false;
  }

  /// Shows an informative fallback dialog if WhatsApp app cannot be launched.
  void _showFallbackDialog(BuildContext context, String message, String phone) {
    showDialog(
      context: context,
      builder: (dlgCtx) {
        final hg = dlgCtx.hg;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: hg.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Could Not Open WhatsApp',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: hg.ink),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WhatsApp was not detected on this device for +$phone.',
                style: TextStyle(fontSize: 13.5, color: hg.inkSecondary),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: hg.surfaceTonal,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: hg.border),
                ),
                child: SelectableText(
                  message,
                  style: TextStyle(fontSize: 12.5, color: hg.ink, height: 1.4),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Dismiss'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copy Text'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: message));
                Navigator.pop(dlgCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Message copied to clipboard'),
                    backgroundColor: hg.success,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
