import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';
import '../auth/welcome_screen.dart';

/// Guardian profile: details from the guardian session (refreshed from the
/// server on open), plus logout. No editing here — profile edits go through
/// the office; the screen shows what the backend has on file.
class GuardianProfileScreen extends StatefulWidget {
  const GuardianProfileScreen({super.key});

  @override
  State<GuardianProfileScreen> createState() => _GuardianProfileScreenState();
}

class _GuardianProfileScreenState extends State<GuardianProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GuardianProvider>(context, listen: false).loadProfile();
    });
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Do you want to exit and log out of your account?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await Provider.of<GuardianProvider>(context, listen: false).logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GuardianProvider>(
      builder: (context, guardian, _) {
        final g = guardian.guardian ?? {};
        return RefreshIndicator(
          onRefresh: guardian.loadProfile,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                  boxShadow: AppTheme.heroShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_outline,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('GUARDIAN',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4)),
                          const SizedBox(height: 3),
                          Text(
                            (g['name'] ?? 'Guardian').toString(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.gapXl),
              const SectionHeader(
                  eyebrow: 'Account', title: 'My Details'),
              const SizedBox(height: AppTheme.gapMd),
              PremiumCard(
                child: Column(
                  children: [
                    _row(Icons.phone_outlined, 'Phone', g['phone']),
                    _row(Icons.email_outlined, 'Email', g['email']),
                    _row(Icons.location_city_outlined, 'City', g['city']),
                    _row(Icons.map_outlined, 'Area', g['area']),
                    _row(Icons.place_outlined, 'Address', g['address']),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.error != null)
                ErrorStateView(
                    message: guardian.error!, onRetry: guardian.loadProfile),
              const SizedBox(height: AppTheme.gapXl),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log Out'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: 12),
              const Text(
                'To change your phone number or address, please contact the BDTuition office — your account is linked to your phone number.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.slate, fontSize: 13),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(IconData icon, String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          SizedBox(
            width: 74,
            child: Text('$label:',
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slate,
                    fontSize: 13)),
          ),
          Expanded(
            child: Text(
              (value == null || value.toString().isEmpty)
                  ? '—'
                  : value.toString(),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
