import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: const Text('Privacy Policy'),
        backgroundColor: hg.canvas,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: hg.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: hg.border, height: 1.0),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(context),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.shield_rounded,
              title: '1. Data Security & Your Property Records',
              content:
                  'HostelGrid is engineered with application sandboxing. All primary operational data—including resident directories, contact information, room and bed allocations, rent dues ledgers, and payment histories—is stored on your own device, in the app\'s private space. HostelGrid does not upload it to any server.\n\nYour hostel business records and resident details belong exclusively to your property. Our platform never inspects, monetizes, or sells your tenant records.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.block_flipped,
              title: '2. Zero Ad Tracking & Analytics Guarantees',
              content:
                  'We believe business productivity tools must never double as advertising platforms:\n• Zero Third-Party Advertising: HostelGrid contains zero advertising SDKs, display ads, or sponsored trackers.\n• Zero Cross-App Tracking: We never track your activity across third-party websites or services.\n• Zero Device Fingerprinting: We do not harvest unique device identifiers, advertising IDs (IDFA/GAID), or telemetry for ad profiling.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.security_rounded,
              title: '3. Zero Data Brokers & No Data Monetization',
              content:
                  '• We Never Sell Data: We never sell, rent, lease, trade, or monetize your business records or resident personal data to third parties under any circumstances.\n• Zero Data Brokers: HostelGrid does not partner with data brokers, marketing aggregates, credit bureaus, or marketing research firms. Your records will never be enriched, traded, or repackaged.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.money_off_csred_rounded,
              title: '4. No Lending, Credit Scoring, or Financial Intermediation',
              content:
                  '• No Credit Underwriting: HostelGrid does not report tenant payment histories to credit rating bureaus or consumer credit agencies.\n• No Lending or Loan Offers: We do not use your tenant records or revenue calculations to market loans, credit lines, payday products, or buy-now-pay-later (BNPL) schemes.\n• Pure Record-Keeping: Dues computations, late fine calculations, and payment tracking are strictly workflow aids for your internal property management.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.phone_android_rounded,
              title: '5. On-Device Storage & DPDP Act (2023)',
              content:
                  '• On-Device Data: Your records are stored strictly on your device in an isolated SQLite database, not on HostelGrid servers. Uninstalling or deleting the app permanently deletes all local data on your device.\n• Purpose Limitation: Tenant details are collected strictly for legitimate property tenancy management and billing.\n• Deletion: You can delete individual resident records, individual payment/due logs, or wipe all local data inside the app at any time.\n• Android Auto-Backup Disabled (allowBackup="false"): Automatic OS cloud backup is disabled so local SQLite records are not silently uploaded until our dedicated encrypted cloud backend is launched.\n• Future Cloud Backend: When our cloud backend is released, optional cloud backup and sync will be provided with explicit notice.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.admin_panel_settings_rounded,
              title: '6. Sign-In & App Security PIN Protection',
              content:
                  'Access to HostelGrid is protected by your sign-in session and an optional 4-digit App Security PIN (configurable right after property setup or in Settings Hub). Your App PIN is stored in encrypted Android secure storage (FlutterSecureStorage) on your device and verified after the splash screen on every launch.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.delete_forever_rounded,
              title: '7. Data Retention & Deletion Rights',
              content:
                  'You control your records:\n• Delete in the app: You can permanently delete individual resident records (Resident Directory), individual payment/due logs (Dues & Collections), or erase all local records via Settings Hub → Delete & Wipe All Local Data.\n• Uninstall or clear data: Uninstalling the app or clearing app storage permanently deletes everything stored on your device. Until our cloud backend is enabled, no external copy exists.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.phonelink_lock_rounded,
              title: '8. Device Permissions We Request',
              content:
                  '• Internet & network state: to check connectivity, run address lookup, and open WhatsApp. Your property records are not sent anywhere.\n• Location (precise/approximate): only when you tap to capture your property location; read once, never in the background. You can deny it in Android settings.\n• Notifications: for due-date, promise-to-pay and incident reminders. Optional.\n• Run after restart: only to restore your scheduled reminders after a phone restart or app update.\n• Vibration: so reminder notifications can vibrate.\n\nStorage is not requested. We do not access your photos, gallery, files or shared storage; your records live in the app\'s own private space. We also do not request camera, microphone, contacts, call log or SMS permissions.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.location_on_outlined,
              title: '9. OpenStreetMap Nominatim Geocoding Disclosure',
              content:
                  'When you configure hostel property location or capture GPS coordinates during onboarding, HostelGrid queries the public OpenStreetMap Nominatim reverse geocoding API to resolve human-readable street addresses. Only approximate latitude and longitude coordinates are submitted for address lookup. No resident personal identifiers (PII), names, phone numbers, or financial records are ever transmitted to OpenStreetMap.',
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              context,
              icon: Icons.mail_outline_rounded,
              title: '10. Support & Contact Information',
              content:
                  'If you have any questions regarding this Privacy Policy, your data rights, or DPDP Act compliance, please contact our privacy compliance team directly at support@hostelgrid.in.',
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(BuildContext context) {
    final hg = context.hg;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hg.vacantSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hg.vacantBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: hg.vacant, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'HostelGrid Privacy Guarantee',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: hg.vacant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your Data Belongs to You.\nZero Ad Tracking | Zero Data Brokers',
            style: TextStyle(
              fontSize: 12.5,
              color: hg.inkSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String content,
  }) {
    final hg = context.hg;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hg.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hg.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: hg.brand, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: hg.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: TextStyle(
              fontSize: 13.5,
              color: hg.inkSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
