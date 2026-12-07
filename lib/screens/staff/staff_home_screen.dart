import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_leads_screen.dart';
import 'staff_assignments_screen.dart';
import 'staff_tuitions_screen.dart';
import 'staff_profile_screen.dart';

/// Staff panel home: dashboard stats + bottom nav
/// (Dashboard / Leads / Assignments / Tuitions / Profile).
/// Every tab reads live data from [StaffProvider]; empty lists are shown
/// honestly with a refresh button — never mock data.
class StaffHomeScreen extends StatefulWidget {
  const StaffHomeScreen({super.key});

  @override
  State<StaffHomeScreen> createState() => _StaffHomeScreenState();
}

class _StaffHomeScreenState extends State<StaffHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Staff Dashboard',
      'Leads',
      'Assignments',
      'Tuitions',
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
              icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          BottomNavigationBarItem(
              icon: Icon(Icons.call_outlined), label: 'Leads'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment_turned_in_outlined),
              label: 'Assignments'),
          BottomNavigationBarItem(
              icon: Icon(Icons.school_outlined), label: 'Tuitions'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: const [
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
                      'Hello, ${(staff.staff?['name'] ?? 'Staff').toString()}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Work your leads, call guardians and track assignments.',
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
