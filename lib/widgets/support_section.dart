import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_contact.dart';
import '../config/theme.dart';
import 'premium.dart';

Future<void> _open(Uri uri) async {
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Nothing to handle — if no app can take the intent we stay put rather
    // than throwing a dialog at the teacher.
  }
}

/// "Get In Touch" card: office addresses, tappable email + hotline, opening
/// hours, and the privacy policy link. Rendered at the bottom of the profile
/// screen so support details and the policy are always reachable in-app
/// (Google Play expects both).
class SupportSection extends StatelessWidget {
  const SupportSection({super.key});

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(AppTheme.gapLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppTheme.sageSoft,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                ),
                child: const Icon(Icons.support_agent_rounded,
                    size: 17, color: AppTheme.forest),
              ),
              const SizedBox(width: 10),
              const Expanded(child: Eyebrow('Get In Touch')),
            ],
          ),
          const SizedBox(height: AppTheme.gapSm),
          const HairlineDivider(),
          const SizedBox(height: AppTheme.gapMd),

          _ContactAction(
            icon: Icons.call_rounded,
            label: 'Hotline',
            value: AppContact.hotline,
            onTap: () => _open(Uri.parse('tel:${AppContact.hotlineDial}')),
          ),
          _ContactAction(
            icon: Icons.mail_outline_rounded,
            label: 'Email',
            value: AppContact.supportEmail,
            onTap: () => _open(Uri.parse('mailto:${AppContact.supportEmail}')),
          ),
          _ContactAction(
            icon: Icons.schedule_rounded,
            label: 'Hours',
            value: AppContact.officeHours,
          ),

          const SizedBox(height: AppTheme.gapSm),
          const HairlineDivider(),
          const SizedBox(height: AppTheme.gapMd),

          _OfficeRow(city: 'Dhaka Office', address: AppContact.dhakaOffice),
          const SizedBox(height: 10),
          _OfficeRow(
              city: 'Chittagong Office', address: AppContact.chittagongOffice),

          const SizedBox(height: AppTheme.gapMd),
          const HairlineDivider(),
          const SizedBox(height: AppTheme.gapMd),

          _ContactAction(
            icon: Icons.privacy_tip_outlined,
            label: 'Legal',
            value: 'Privacy Policy',
            trailing: Icons.open_in_new_rounded,
            onTap: () => _open(Uri.parse(AppContact.privacyPolicyUrl)),
          ),
        ],
      ),
    );
  }
}

class _ContactAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final IconData? trailing;
  final VoidCallback? onTap;

  const _ContactAction({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tappable = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon,
                size: 17,
                color: tappable ? AppTheme.forest : AppTheme.muted),
            const SizedBox(width: 12),
            SizedBox(
              width: 62,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: tappable ? AppTheme.forest : AppTheme.ink,
                ),
              ),
            ),
            if (trailing != null)
              Icon(trailing, size: 15, color: AppTheme.muted),
          ],
        ),
      ),
    );
  }
}

class _OfficeRow extends StatelessWidget {
  final String city;
  final String address;

  const _OfficeRow({required this.city, required this.address});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.location_on_outlined,
            size: 17, color: AppTheme.accentColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                city,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                address,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: AppTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small "BDTuition Teacher · v1.0.0" footer line. Support asks for this
/// constantly, and it tells a teacher whether they are on the latest build.
class AppVersionLine extends StatelessWidget {
  const AppVersionLine({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'BDTuition Teacher  ·  v${AppContact.appVersion}',
        style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
      ),
    );
  }
}

/// One-line "Privacy Policy" link for auth screens, where a full card would be
/// too heavy but the policy still has to be reachable before sign-up.
class PrivacyPolicyLink extends StatelessWidget {
  final String prefix;

  const PrivacyPolicyLink({
    super.key,
    this.prefix = 'By continuing you agree to our',
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '$prefix ',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted),
          ),
          InkWell(
            onTap: () => _open(Uri.parse(AppContact.privacyPolicyUrl)),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Privacy Policy',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.forest,
                  decoration: TextDecoration.underline,
                  decorationColor: AppTheme.forest,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
