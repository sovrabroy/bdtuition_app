import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';
import '../auth/welcome_screen.dart';
import 'guardian_apply_screen.dart';
import 'guardian_demos_screen.dart';
import 'guardian_review_screen.dart';
import 'guardian_requests_screen.dart';
import 'guardian_profile_screen.dart';
import 'guardian_teachers_screen.dart';

/// Guardian panel home. Shows the teacher(s) assigned to this guardian, pulled
/// from the live API (matched by the guardian's phone against the tuition's
/// guardian number on the backend). Also entry points to apply for a tutor
/// and to review the assigned teacher.
class GuardianHomeScreen extends StatefulWidget {
  const GuardianHomeScreen({super.key});

  @override
  State<GuardianHomeScreen> createState() => _GuardianHomeScreenState();
}

class _GuardianHomeScreenState extends State<GuardianHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GuardianProvider>(context, listen: false).loadMyTeachers();
    });
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Do you want to exit and log out of your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout != true) return;
    if (!mounted) return;

    final guardian = Provider.of<GuardianProvider>(context, listen: false);
    await guardian.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Guardian Panel',
      'My Teachers',
      'My Demos & Visits',
      'My Requests & Reviews',
      'My Profile',
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_currentIndex]),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const GuardianApplyScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Apply for Tutor'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppTheme.forest,
        unselectedItemColor: AppTheme.muted,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.people_outline), label: 'Teachers'),
          BottomNavigationBarItem(
              icon: Icon(Icons.event_available_outlined), label: 'Demos'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment_outlined), label: 'Requests'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
      body: _currentIndex == 0
          ? _homeTab()
          : _currentIndex == 1
              ? const GuardianTeachersScreen()
              : _currentIndex == 2
                  ? const GuardianDemosScreen()
                  : _currentIndex == 3
                      ? const GuardianRequestsScreen()
                      : const GuardianProfileScreen(),
    );
  }

  Widget _homeTab() {
    return Consumer<GuardianProvider>(
        builder: (context, guardian, _) {
          return RefreshIndicator(
            onRefresh: guardian.loadMyTeachers,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _greeting(guardian),
                const SizedBox(height: AppTheme.gapXl),
                const SectionHeader(
                  eyebrow: 'Your Tutor',
                  title: 'Assigned Teacher',
                ),
                const SizedBox(height: AppTheme.gapMd),
                if (guardian.teachersLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (guardian.teachers.isEmpty)
                  _emptyState(guardian)
                else
                  ...guardian.teachers.map(_teacherCard),
              ],
            ),
          );
        },
      );
  }

  Widget _greeting(GuardianProvider guardian) {
    final name = (guardian.guardian?['name'] ?? 'Guardian').toString();
    return FadeIn(
      child: Container(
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
                  Text(
                    'WELCOME',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(GuardianProvider guardian) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: EmptyState(
        icon: Icons.person_search_outlined,
        title: 'No tutor assigned yet',
        message: guardian.error ??
            'Once a tutor is appointed to your number, they will appear here.',
        action: OutlinedButton.icon(
          onPressed: guardian.loadMyTeachers,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ),
    );
  }

  Widget _teacherCard(dynamic item) {
    final teacher = item['teacher'] as Map<String, dynamic>?;
    final tuition = item['tuition'] as Map<String, dynamic>?;
    final photo = ApiConfig.resolveImageUrl(teacher?['photo']);
    final name = teacher?['name'] ?? 'Teacher';
    final teacherId = teacher?['id'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppTheme.sageSoft,
                  backgroundImage: photo != null ? NetworkImage(photo) : null,
                  child: photo == null
                      ? const Icon(Icons.person, size: 30, color: AppTheme.forest)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (teacher?['code'] != null) ...[
                        const SizedBox(height: 2),
                        Text('Code: ${teacher!['code']}',
                            style: const TextStyle(
                                color: AppTheme.slate, fontSize: 13)),
                      ],
                      if (item['status'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _statusChip(item['status'].toString()),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            const HairlineDivider(),
            const SizedBox(height: AppTheme.gapSm),
            if (teacher?['phone'] != null)
              _row(Icons.phone_outlined, 'Phone', teacher!['phone'].toString()),
            if (teacher?['university'] != null)
              _row(Icons.school_outlined, 'University',
                  teacher!['university'].toString()),
            if (teacher?['department'] != null)
              _row(Icons.menu_book_outlined, 'Department',
                  teacher!['department'].toString()),
            if (tuition?['subjects'] != null)
              _row(Icons.book_outlined, 'Subjects',
                  tuition!['subjects'].toString()),
            if (tuition?['class'] != null)
              _row(Icons.grade_outlined, 'Class', tuition!['class'].toString()),
            if (tuition?['salary'] != null)
              _row(Icons.payments_outlined, 'Salary', '৳${tuition!['salary']}'),
            const SizedBox(height: AppTheme.gapMd),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: teacherId == null
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => GuardianReviewScreen(
                                  teacherId: teacherId is int
                                      ? teacherId
                                      : int.tryParse('$teacherId') ?? 0,
                                  teacherName: name.toString(),
                                  assignmentId: item['assignment_id'] is int
                                      ? item['assignment_id']
                                      : int.tryParse(
                                          '${item['assignment_id']}'),
                                ),
                              ),
                            ),
                    icon: const Icon(Icons.star_outline, size: 18),
                    label: const Text('Review Your Tutor'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color c = AppTheme.textSecondary;
    if (s.contains('active') || s.contains('confirm')) c = AppTheme.successColor;
    if (s.contains('pending')) c = AppTheme.warningColor;
    if (s.contains('cancel')) c = AppTheme.errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          Text('$label:  ',
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.slate,
                  fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.ink,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
