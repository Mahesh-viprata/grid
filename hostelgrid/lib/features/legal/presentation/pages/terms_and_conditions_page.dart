import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class TermsAndConditionsPage extends StatelessWidget {
  const TermsAndConditionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: AppBar(
        title: const Text('Terms of Service'),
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
            _buildClauseCard(
              context,
              number: '1',
              title: 'Acceptance of Terms',
              content:
                  'These Terms of Service ("Terms") constitute a legally binding agreement between your business, hostel, or PG management entity ("Operator", "You") and HostelGrid ("We", "Us"). By accessing or using the HostelGrid application, you acknowledge that you have read, understood, and agree to be bound by these Terms and our Privacy Policy.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '2',
              title: 'Service Description & Scope',
              content:
                  'HostelGrid is a hostel management app engineered for paying guest (PG) owners, hostel administrators, and co-living operators. The Service provides room and bed matrix inventory tracking, resident directories, rent cycle calculations, dues tracking, payment receipts, and vacating pipelines. HostelGrid is a software tool, not a real estate broker, leasing agency, or payment escrow agent.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '3',
              title: 'Data Ownership & Property Governance',
              content:
                  'You retain 100% full legal ownership, title, and intellectual property rights to all property data, resident directories, resident details, dues ledgers, and transaction histories entered into HostelGrid. Our platform never sells, licenses, or monetizes your data. Your data is stored on your own device, not on HostelGrid servers. Uninstalling the app or clearing its data permanently deletes it, and we cannot restore it, so please keep your own backups.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '4',
              title: 'On-Device Storage & DPDP Act (2023)',
              content:
                  'Your records are stored on your device, not on HostelGrid servers. Operators act as Data Fiduciaries under the DPDP Act, 2023, and agree to collect resident personal data with lawful basis and explicit consent.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '5',
              title: 'Super Admin Account Provisioning',
              content:
                  'Hostel owner and property accounts are provisioned directly by platform Super Administrators via a secure administration portal. There is no open public registration where unauthorized third parties can access tenant registers.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '6',
              title: 'Account Credentials & Security',
              content:
                  'Administrative access to HostelGrid is restricted to authorized property administrators and staff. You are responsible for maintaining the confidentiality of your login credentials and master PINs. Please notify support@hostelgrid.in immediately if you suspect unauthorized access.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '7',
              title: 'Permitted Commercial Use & Compliance',
              content:
                  'You represent and warrant that your utilization of the Service complies with all applicable local, state, and national regulations governing rental accommodations, guest house registrations, and fair debt collection practices. Resident personal details must be collected with appropriate consent.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '8',
              title: 'Prohibited Activities',
              content:
                  'You agree not to decompile, reverse engineer, or disassemble the application; resell, sublicense, or distribute the software without written authorization; interfere with HostelGrid\'s servers or security; or use the software for harassment or illegal activities.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '9',
              title: 'Financial Disclaimer & No Banking Services',
              content:
                  'HostelGrid calculates dues, late fines, security deposits, and maintenance charges according to rules configured by the Operator. HostelGrid is not a bank, NBFC, or payment gateway. All monetary settlements occur directly between the Operator and the Resident.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '10',
              title: 'Third-Party Services & Integrations',
              content:
                  'The application may interface with third-party tools such as WhatsApp (messages open pre-filled for you to review and send), UPI apps, or OpenStreetMap. Your usage of these third-party platforms is subject to their respective terms and conditions.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '11',
              title: 'Intellectual Property',
              content:
                  'HostelGrid, including its UI design, visual bed matrix interfaces, logos, code, and documentation, is the proprietary property of HostelGrid and protected by intellectual property laws.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '12',
              title: 'Limitation of Liability',
              content:
                  'To the maximum extent permitted by applicable law, HostelGrid shall not be liable for any indirect, incidental, punitive, or consequential damages, including loss of data or business interruption.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '13',
              title: 'Modifications to Terms',
              content:
                  'HostelGrid reserves the right to modify these Terms. Operators will be notified of material changes through application updates or prominent notices.',
            ),
            const SizedBox(height: 16),
            _buildClauseCard(
              context,
              number: '14',
              title: 'Contact Information',
              content:
                  'For inquiries or questions concerning these Terms, please reach out to our legal and support team at support@hostelgrid.in.',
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
        color: hg.brandSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hg.occupiedBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.gavel_rounded, color: hg.brand, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'HostelGrid Terms of Service',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: hg.brand,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Effective Date: January 1, 2026 | Version 2026.1\nFor PG & Hostel Operators',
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

  Widget _buildClauseCard(
    BuildContext context, {
    required String number,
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
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: hg.surfaceTonal,
                  shape: BoxShape.circle,
                  border: Border.all(color: hg.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  number,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: hg.brand,
                  ),
                ),
              ),
              const SizedBox(width: 10),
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
