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
import '../../widgets/no_app_access.dart';
import '../auth/welcome_screen.dart';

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
  /// Tabs are keyed so the index survives hidden (unpermitted) tabs.
  void goToTab(String key) {
    final tabs = _visibleTabs(
        Provider.of<StaffProvider>(context, listen: false));
    final i = tabs.indexWhere((t) => t.key == key);
    if (i >= 0) setState(() => _currentIndex = i);
  }

  /// Bottom-nav tabs, in order. `permission` hides the tab when the
  /// staff member lacks it; null (Profile) is always shown — it holds
  /// Log Out.
  static const _allTabs = [
    _HomeTab('my_tuition', 'My Tuition', 'My Tuition',
        Icons.school_outlined, 'app.my_tuition'),
    _HomeTab('dashboard', 'Staff Dashboard', 'Dashboard',
        Icons.dashboard_outlined, 'app.dashboard'),
    _HomeTab('call_leads', 'Call Leads', 'Call Leads',
        Icons.call_outlined, 'app.call_leads'),
    _HomeTab('manage', 'Manage Assignments', 'Manage',
        Icons.assignment_turned_in_outlined, 'app.assignments'),
    _HomeTab('tuitions', 'Manage Tuitions', 'Tuitions',
        Icons.school_outlined, 'app.tuitions'),
    _HomeTab('profile', 'My Profile', 'Profile', Icons.person_outline,
        null),
  ];

  List<_HomeTab> _visibleTabs(StaffProvider staff) => _allTabs
      .where((t) =>
          t.permission == null || staff.hasPermission(t.permission!))
      .toList();

  Widget _tabScreen(String key) {
    switch (key) {
      case 'my_tuition':
        return const StaffMyTuitionScreen();
      case 'dashboard':
        return const _DashboardTab();
      case 'call_leads':
        return const StaffLeadsScreen();
      case 'manage':
        return const StaffAssignmentsScreen();
      case 'tuitions':
        return const StaffTuitionsScreen();
      default:
        return const StaffProfileScreen();
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content:
            const Text('Do you want to exit and log out of your account?'),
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadDashboard();
      staff.loadProfile();
      staff.loadUnreadCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        // No app permissions at all: say so honestly instead of
        // showing an empty panel.
        if (staff.hasNoAppAccess) {
          return NoAppAccessScreen(onLogout: _logout);
        }
        final tabs = _visibleTabs(staff);
        final index = _currentIndex < tabs.length ? _currentIndex : 0;
        // The My Tuition tab renders its own dark teal header (title +
        // count badge + refresh), so the home AppBar is hidden there —
        // otherwise the title would appear twice.
        final isMyTuition = tabs[index].key == 'my_tuition';
        return Scaffold(
          appBar: isMyTuition
              ? null
              : AppBar(title: Text(tabs[index].title)),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8EC)),
              ),
            ),
            child: BottomNavigationBar(
              currentIndex: index,
              onTap: (i) => setState(() => _currentIndex = i),
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.white,
              elevation: 0,
              selectedItemColor: const Color(0xFF0F4C5C),
              unselectedItemColor: const Color(0xFF5C6F78),
              selectedFontSize: 11,
              unselectedFontSize: 11,
              items: tabs
                  .map((t) => BottomNavigationBarItem(
                      icon: Icon(t.icon), label: t.shortLabel))
                  .toList(),
            ),
          ),
          body: IndexedStack(
            index: index,
            children: tabs.map((t) => _tabScreen(t.key)).toList(),
          ),
        );
      },
    );
  }
}

/// One bottom-nav tab of the staff home.
class _HomeTab {
  final String key;
  final String title;
  final String shortLabel;
  final IconData icon;
  final String? permission;

  const _HomeTab(
      this.key, this.title, this.shortLabel, this.icon, this.permission);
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
                // Each shortcut is shown only with its App Permission;
                // a section header appears only if it has any shortcut.
                ..._dashboardSection(
                  context,
                  staff,
                  eyebrow: 'Call Panel',
                  title: 'Call Work',
                  subtitle:
                      'call.bdtuition.com — leads, calling, call logs and demos.',
                  actions: [
                    if (staff.hasPermission('app.my_tuition'))
                      _quickAction(context, Icons.school_outlined, 'My Tuition',
                          'Tuitions assigned to you — call, approve, assign',
                          'my_tuition'),
                    if (staff.hasPermission('app.call_leads'))
                      _quickAction(context, Icons.call_outlined, 'Call Leads',
                          'Call guardians and update lead status', 'call_leads'),
                    if (staff.hasPermission('app.call_leads'))
                      _quickAction(context, Icons.phone_in_talk_outlined,
                          'Call Panel Leads',
                          'Real call-panel leads: New / Called / Interested / Follow Up',
                          null,
                          screen: const StaffCallLeadsScreen()),
                    if (staff.hasPermission('app.call_logs'))
                      _quickAction(context, Icons.history_outlined, 'Call Logs',
                          'Your calls, with recordings when available', null,
                          screen: const StaffCallLogsScreen()),
                    // My Calls is call history + stats, so it follows
                    // the call-logs permission (no separate ability).
                    if (staff.hasPermission('app.call_logs'))
                      _quickAction(context, Icons.phone_in_talk_outlined,
                          'My Calls',
                          'Your call stats + filtered call history with recordings',
                          null,
                          screen: const StaffMyCallsScreen()),
                    if (staff.hasPermission('app.tutor_requests'))
                      _quickAction(context, Icons.inbox_outlined, 'Requests',
                          'Tutor and guardian-number requests to approve or reject',
                          null,
                          screen: const StaffRequestsScreen()),
                    if (staff.hasPermission('app.notifications'))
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
                    if (staff.hasPermission('app.demos'))
                      _quickAction(context, Icons.school_outlined, 'Demo Classes',
                          'Scheduled demos and OTP verification', null,
                          screen: const StaffDemosScreen()),
                  ],
                ),
                // ── Unified panel: Manage side ────────────────────────
                ..._dashboardSection(
                  context,
                  staff,
                  eyebrow: 'Manage Panel',
                  title: 'Manage Work',
                  subtitle:
                      'manage.bdtuition.com — assignments, tuitions, approvals and teachers.',
                  actions: [
                    if (staff.hasPermission('app.assignments'))
                      _quickAction(
                          context,
                          Icons.assignment_turned_in_outlined,
                          'Manage Assignments',
                          'All assignments, with Cancellation Pending badges',
                          'manage'),
                    if (staff.hasPermission('app.cancellation_requests'))
                      _quickAction(
                          context,
                          Icons.cancel_schedule_send_outlined,
                          'Cancellation Requests',
                          'Pending cancellations — approve / reject (admin only)',
                          null,
                          screen:
                              const StaffAssignmentCancellationsScreen()),
                    if (staff.hasPermission('app.tuitions'))
                      _quickAction(context, Icons.school_outlined,
                          'Manage Tuitions', 'Tuition list, details and approval',
                          'tuitions'),
                    if (staff.hasPermission('app.teachers'))
                      _quickAction(context, Icons.people_outline, 'Teachers',
                          'Teachers you can assign to a tuition', null,
                          screen: const StaffTeachersScreen()),
                    if (staff.hasPermission('app.transactions'))
                      _quickAction(context, Icons.receipt_long_outlined,
                          'Transactions',
                          'All transactions, receipts and office costs', null,
                          screen: const StaffTransactionsScreen()),
                    if (staff.hasPermission('app.guardian_requests'))
                      _quickAction(
                          context,
                          Icons.family_restroom_outlined,
                          'Guardian Requests',
                          'Guardians waiting for a tutor',
                          null,
                          screen: const StaffGuardianRequestsScreen()),
                    if (staff.hasPermission('app.areas'))
                      _quickAction(context, Icons.place_outlined, 'Areas',
                          'Manage the areas tuitions are posted in', null,
                          screen: const StaffAreasScreen()),
                    if (staff.hasPermission('app.settings'))
                      _quickAction(context, Icons.settings_outlined, 'Settings',
                          'Your profile and the office WhatsApp numbers', null,
                          screen: const StaffSettingsScreen()),
                  ],
                ),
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
      String subtitle, String? tabKey,
      {Widget? screen, String? badge}) {
    return PremiumCard(
      onTap: () {
        if (screen != null) {
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => screen));
        } else if (tabKey != null) {
          _goToTab(context, tabKey);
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

  void _goToTab(BuildContext context, String key) {
    final state = context.findAncestorStateOfType<_StaffHomeScreenState>();
    state?.goToTab(key);
  }

  /// One dashboard section: header + actions joined with 10px gaps.
  /// Empty when the staff member has none of the section's permissions.
  List<Widget> _dashboardSection(
    BuildContext context,
    StaffProvider staff, {
    required String eyebrow,
    required String title,
    required String subtitle,
    required List<Widget> actions,
  }) {
    if (actions.isEmpty) return const [];
    final out = <Widget>[
      SectionHeader(eyebrow: eyebrow, title: title, subtitle: subtitle),
      const SizedBox(height: AppTheme.gapMd),
    ];
    for (var i = 0; i < actions.length; i++) {
      if (i > 0) out.add(const SizedBox(height: 10));
      out.add(actions[i]);
    }
    out.add(const SizedBox(height: AppTheme.gapXl));
    return out;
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
