import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../auth/welcome_screen.dart';
import 'staff_change_password_screen.dart';
import 'staff_settings_screen.dart';

/// Staff profile tab: staff details from the session (refreshed from the
/// server on open), plus logout.
class StaffProfileScreen extends StatefulWidget {
  const StaffProfileScreen({super.key});

  @override
  State<StaffProfileScreen> createState() => _StaffProfileScreenState();
}

class _StaffProfileScreenState extends State<StaffProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadProfile();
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
    await Provider.of<StaffProvider>(context, listen: false).logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        final s = staff.staff ?? {};
        return RefreshIndicator(
          onRefresh: staff.loadProfile,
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
                      child: const Icon(Icons.headset_mic_rounded,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('STAFF',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4)),
                          const SizedBox(height: 3),
                          Text(
                            // The admin table has no name column — the
                            // backend returns the admin's username as
                            // `name`; fall back to username here too.
                            (s['name'] ?? s['username'] ?? 'Staff')
                                .toString(),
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
              const SectionHeader(eyebrow: 'Account', title: 'My Details'),
              const SizedBox(height: AppTheme.gapMd),
              PremiumCard(
                child: Column(
                  children: [
                    _row(Icons.person_outline, 'Name', s['name']),
                    _row(Icons.badge_outlined, 'Username', s['username']),
                    _row(Icons.email_outlined, 'Email', s['email']),
                    _row(Icons.phone_outlined, 'Phone',
                        s['phone'] ?? s['phone_number']),
                    _row(Icons.work_outline, 'Role', s['role']),
                    _row(Icons.group_outlined, 'Staff group',
                        _sourceLabel(s['source'])),
                    _row(Icons.phone_in_talk_outlined, 'Extension',
                        s['extension']),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (staff.error != null)
                ErrorStateView(
                    message: staff.error!, onRetry: staff.loadProfile),
              const SizedBox(height: AppTheme.gapXl),
              // The Settings screen is the ONE entry point for profile
              // edit + office WhatsApp numbers (the old dashboard
              // "Settings" shortcut was the same screen, so it was
              // removed). Show the button when the staff member has
              // either ability — a settings-only staff member must
              // still reach the WhatsApp numbers.
              if (staff.hasPermission('app.profile_edit') ||
                  staff.hasPermission('app.settings'))
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StaffSettingsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Edit Profile & Settings'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (staff.hasPermission('app.change_password'))
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const StaffChangePasswordScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Change Password'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: AppTheme.gapMd),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log Out'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    minimumSize: const Size(0, 48)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Which staff group this login came from (backend tags it in
  /// `staff.source`): Manage agents are the main staff.
  String _sourceLabel(dynamic source) {
    switch (source?.toString()) {
      case 'manage_agent':
        return 'Manage Staff — Agent';
      case 'manage_admin':
        return 'Manage Staff — Admin';
      case 'call':
        return 'Call Staff';
      default:
        return 'Staff';
    }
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
