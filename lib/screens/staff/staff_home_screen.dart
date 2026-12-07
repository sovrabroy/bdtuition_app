import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_leads_screen.dart';
import 'staff_my_tuition_screen.dart';
import 'staff_call_leads_screen.dart';
import 'staff_assignments_screen.dart';
import 'staff_tuitions_screen.dart';
import 'staff_profile_screen.dart';
import 'staff_teachers_screen.dart';
import 'staff_call_logs_screen.dart';
import 'staff_my_calls_screen.dart';
import 'staff_requests_screen.dart';
import 'staff_notifications_screen.dart';
import 'staff_transactions_screen.dart';
import 'staff_areas_screen.dart';
import 'staff_settings_screen.dart';
import 'staff_demos_screen.dart';
import 'staff_guardian_requests_screen.dart';
import 'staff_assignment_cancellations_screen.dart';

/// Staff panel home: ONE unified panel for BOTH staff websites —
/// call.bdtuition.com (call leads, calling, call logs, demos) and
/// manage.bdtuition.com (assignments, tuitions, approvals) — sharing one
/// staff login/session. Bottom nav: Dashboard / Call Leads / Assignments /
/// Tuitions / Profile. The dashboard groups its quick actions under
/// "Call Panel" and "Manage Panel" so staff always know which side of
/// the office a feature belongs to, without a second login.
class StaffHomeScreen extends StatefulWidget {
  const StaffHomeScreen({super.key});

  @override
  State<StaffHomeScreen> createState() => _StaffHomeScreenState();
}

class _StaffHomeScreenState extends State<StaffHomeScreen> {
  int _currentIndex = 0;

  /// Switch to a bottom-nav tab (used by dashboard quick actions).
  void goToTab(int index) => setState(() => _currentIndex = index);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadDashboard();
      staff.loadUnreadCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'My Tuition',
      'Staff Dashboard',
      'Call Leads',
      'Manage Assignments',
      'Manage Tuitions',
      'My Profile',
    ];
    return Scaffold(
      appBar: AppBar(title: Text(titles[_currentIndex])),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppTheme.forest,
        unselectedItemColor: AppTheme.muted,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.school_outlined), label: 'My Tuition'),
          BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          BottomNavigationBarItem(
              icon: Icon(Icons.call_outlined), label: 'Call Leads'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment_turned_in_outlined),
              label: 'Manage'),
          BottomNavigationBarItem(
              icon: Icon(Icons.school_outlined), label: 'Tuitions'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          StaffMyTuitionScreen(),
          _DashboardTab(),
          StaffLeadsScreen(),
          StaffAssignmentsScreen(),
          StaffTuitionsScreen(),
          StaffProfileScreen(),
        ],
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        final d = staff.dashboard;
        int countOf(String key) {
          final v = d[key];
          if (v is num) return v.toInt();
          return int.tryParse('$v') ?? 0;
        }

        return RefreshIndicator(
          onRefresh: staff.loadDashboard,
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('STAFF PANEL',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4)),
                    const SizedBox(height: 3),
                    Text(
                      'Hello, ${staff.displayName}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Call + Manage in one place — work your leads, call guardians and track assignments.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.gapXl),
              if (staff.dashboardLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (staff.error != null && d.isEmpty)
                ErrorStateView(
                    message: staff.error!, onRetry: staff.loadDashboard)
              else ...[
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.6,
                  children: [
                    _stat('Total Leads', countOf('total_leads'),
                        Icons.call_outlined),
                    _stat('New Leads', countOf('new_leads'),
                        Icons.fiber_new_outlined),
                    _stat('Contacted', countOf('contacted_leads'),
                        Icons.phone_in_talk_outlined),
                    _stat('Booked', countOf('booked_leads'),
                        Icons.check_circle_outline),
                    _stat('Cancelled', countOf('cancelled_leads'),
                        Icons.cancel_outlined),
                    _stat('Assignments', countOf('total_assignments'),
                        Icons.assignment_turned_in_outlined),
                    _stat('Tuitions', countOf('total_tuitions'),
                        Icons.school_outlined),
                    _stat('Teachers', countOf('total_teachers'),
                        Icons.people_outline),
                    _stat('Guardian Requests',
                        countOf('total_guardian_requests'),
                        Icons.family_restroom_outlined),
                  ],
                ),
                const SizedBox(height: AppTheme.gapXl),
                // ── Unified panel: Call side ──────────────────────────
                const SectionHeader(
                    eyebrow: 'Call Panel',
                    title: 'Call Work',
                    subtitle:
                        'call.bdtuition.com — leads, calling, call logs and demos.'),
                const SizedBox(height: AppTheme.gapMd),
                _quickAction(context, Icons.school_outlined, 'My Tuition',
                    'Tuitions assigned to you — call, approve, assign', 0),
                const SizedBox(height: 10),
                _quickAction(context, Icons.call_outlined, 'Call Leads',
                    'Call guardians and update lead status', 2),
                const SizedBox(height: 10),
                // Real Call-DB leads (mohaqtzn_call.leads) — the call
                // panel's own list, not the Manage tuitions above.
                _quickAction(context, Icons.phone_in_talk_outlined,
                    'Call Panel Leads',
                    'Real call-panel leads: New / Called / Interested / Follow Up',
                    null,
                    screen: const StaffCallLeadsScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.history_outlined, 'Call Logs',
                    'Your calls, with recordings when available', null,
                    screen: const StaffCallLogsScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.phone_in_talk_outlined, 'My Calls',
                    'Your call stats + filtered call history with recordings',
                    null,
                    screen: const StaffMyCallsScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.inbox_outlined, 'Requests',
                    'Tutor and guardian-number requests to approve or reject',
                    null,
                    screen: const StaffRequestsScreen()),
                const SizedBox(height: 10),
                _quickAction(
                    context,
                    Icons.notifications_outlined,
                    'Notifications',
                    staff.unreadCount > 0
                        ? '${staff.unreadCount} unread notification(s)'
                        : 'Staff notifications inbox',
                    null,
                    screen: const StaffNotificationsScreen(),
                    badge: staff.unreadCount > 0
                        ? '${staff.unreadCount}'
                        : null),
                const SizedBox(height: 10),
                _quickAction(context, Icons.school_outlined, 'Demo Classes',
                    'Scheduled demos and OTP verification', null,
                    screen: const StaffDemosScreen()),
                const SizedBox(height: AppTheme.gapXl),
                // ── Unified panel: Manage side ────────────────────────
                const SectionHeader(
                    eyebrow: 'Manage Panel',
                    title: 'Manage Work',
                    subtitle:
                        'manage.bdtuition.com — assignments, tuitions, approvals and teachers.'),
                const SizedBox(height: AppTheme.gapMd),
                _quickAction(context, Icons.assignment_turned_in_outlined,
                    'Manage Assignments',
                    'All assignments, with Cancellation Pending badges', 3),
                const SizedBox(height: 10),
                _quickAction(
                    context,
                    Icons.cancel_schedule_send_outlined,
                    'Cancellation Requests',
                    'Pending cancellations — approve / reject (admin only)',
                    null,
                    screen: const StaffAssignmentCancellationsScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.school_outlined,
                    'Manage Tuitions',
                    'Tuition list, details and approval', 4),
                const SizedBox(height: 10),
                _quickAction(context, Icons.people_outline, 'Teachers',
                    'Teachers you can assign to a tuition', null,
                    screen: const StaffTeachersScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.receipt_long_outlined,
                    'Transactions',
                    'All transactions, receipts and office costs', null,
                    screen: const StaffTransactionsScreen()),
                const SizedBox(height: 10),
                _quickAction(
                    context,
                    Icons.family_restroom_outlined,
                    'Guardian Requests',
                    'Guardians waiting for a tutor',
                    null,
                    screen: const StaffGuardianRequestsScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.place_outlined, 'Areas',
                    'Manage the areas tuitions are posted in', null,
                    screen: const StaffAreasScreen()),
                const SizedBox(height: 10),
                _quickAction(context, Icons.settings_outlined, 'Settings',
                    'Your profile and the office WhatsApp numbers', null,
                    screen: const StaffSettingsScreen()),
                const SizedBox(height: AppTheme.gapMd),
                const Text(
                  'Counts come from the live staff API. If a count shows 0, '
                  'it means there is genuinely nothing there yet — not a '
                  'loading error.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.slate, fontSize: 12),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// A dashboard shortcut. [tabIndex] switches to a bottom-nav tab;
  /// [screen] instead pushes a full screen (Teachers, Call Logs, …).
  /// [badge] shows a small count chip (e.g. unread notifications).
  Widget _quickAction(BuildContext context, IconData icon, String title,
      String subtitle, int? tabIndex,
      {Widget? screen, String? badge}) {
    return PremiumCard(
      onTap: () {
        if (screen != null) {
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => screen));
        } else if (tabIndex != null) {
          _goToTab(context, tabIndex);
        }
      },
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.sageSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: Icon(icon, color: AppTheme.forest, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: const TextStyle(
                        color: AppTheme.slate, fontSize: 12)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 14, color: AppTheme.muted),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.errorColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(badge,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ],
      ),
    );
  }

  void _goToTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_StaffHomeScreenState>();
    state?.goToTab(index);
  }

  Widget _stat(String label, int value, IconData icon) {
    return PremiumCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.forest, size: 22),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink),
          ),
          Text(label,
              style: const TextStyle(color: AppTheme.slate, fontSize: 13)),
        ],
      ),
    );
  }
}
