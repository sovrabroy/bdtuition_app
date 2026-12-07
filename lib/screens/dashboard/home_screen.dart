import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/teacher_provider.dart';
import '../../services/nearby_tuition_notifier.dart';
import '../../services/location_logger.dart';
import '../auth/login_screen.dart';
import 'dashboard_screen.dart';
import '../tuitions/tuition_list_screen.dart';
import '../tuitions/tuition_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../guardians/guardian_list_screen.dart';
import '../payments/payment_screen.dart';
import '../demo/demo_dashboard_screen.dart';
import '../notifications/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  void _goToTab(int index) {
    if (index >= 0 && index < 6) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final teacherProvider =
          Provider.of<TeacherProvider>(context, listen: false);
      teacherProvider.loadDashboard();
      teacherProvider.loadUnreadCount();
      _startNearbyNotifier();
      // Best-effort location ping so the admin 30-day trail builds up over
      // normal use. Silent — only logs if permission is already granted.
      LocationLogger.log(context: 'app_open');
    });
  }

  @override
  void dispose() {
    NearbyTuitionNotifier.instance.onMatch = null;
    NearbyTuitionNotifier.instance.stop();
    super.dispose();
  }

  /// Starts the in-app watcher that pops up when a tuition in the teacher's
  /// expected area appears. Offline/system notifications are handled separately
  /// (see NOTIFICATIONS_SETUP.md).
  void _startNearbyNotifier() {
    final notifier = NearbyTuitionNotifier.instance;
    notifier.onMatch = _showNearbyPopup;
    notifier.start();
  }

  void _showNearbyPopup(Map<String, dynamic> t) {
    if (!mounted) return;
    final area = (t['area'] ?? t['location'] ?? '').toString();
    final city = (t['city'] ?? t['district'] ?? '').toString();
    final code = (t['tuition_code'] ?? t['code'] ?? '').toString();
    final salary = (t['salary'] ?? t['salary_amount'] ?? '').toString();
    final location = [area, city].where((s) => s.isNotEmpty).join(', ');
    final id = t['id'];

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: const BoxDecoration(
                color: AppTheme.sageSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_active_rounded,
                  color: AppTheme.forest, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Text('New tuition near you')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (code.isNotEmpty)
              Text(code,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppTheme.ink)),
            if (location.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 16, color: AppTheme.slate),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(location,
                        style: const TextStyle(color: AppTheme.slate)),
                  ),
                ],
              ),
            ],
            if (salary.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.sageSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('৳$salary /month',
                    style: const TextStyle(
                        color: AppTheme.forest,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ),
            ],
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Dismiss'),
          ),
          if (id is int)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TuitionDetailScreen(tuitionId: id),
                  ),
                );
              },
              child: const Text('View'),
            ),
        ],
      ),
    );
  }

  /// Asks the teacher to confirm before signing out, then clears the session
  /// and returns to the login screen. Prevents accidental taps on the logout
  /// icon from ending the session with no warning.
  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Log out?'),
        content:
            const Text('Do you want to exit and log out of your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    if (shouldLogout != true) return;
    if (!mounted) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    await auth.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(onNavigateTab: _goToTab),
      const TuitionListScreen(),
      const DemoDashboardScreen(),
      const GuardianListScreen(),
      const PaymentScreen(),
      const ProfileScreen(),
    ];

    return PopScope(
      // Don't let a single back-press close the app. If the user isn't on the
      // Dashboard tab, back returns them there; on the Dashboard, back asks for
      // an exit confirmation.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
          return;
        }
        final shouldExit = await _confirmExit();
        if (shouldExit) {
          // Close the app.
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: RichText(
            text: const TextSpan(
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
              children: [
                TextSpan(text: 'BD', style: TextStyle(color: AppTheme.gold)),
                TextSpan(text: 'Tuition', style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
          actions: [
            // Notifications inbox (audit item 13) with unread badge.
            Consumer<TeacherProvider>(
              builder: (context, provider, _) {
                final unread = provider.unreadCount;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_rounded),
                      tooltip: 'Notifications',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ).then((_) {
                          if (mounted) {
                            Provider.of<TeacherProvider>(context,
                                    listen: false)
                                .loadUnreadCount();
                          }
                        });
                      },
                    ),
                    if (unread > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppTheme.errorColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: IconButton(
                icon: const Icon(Icons.logout_rounded),
                tooltip: 'Log out',
                onPressed: _confirmLogout,
              ),
            ),
          ],
        ),
        body: screens[_currentIndex],
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: AppTheme.line)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.forest.withOpacity(0.04),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (i) => setState(() => _currentIndex = i),
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: AppTheme.forest,
            unselectedItemColor: AppTheme.muted,
            showUnselectedLabels: true,
            elevation: 0,
            selectedFontSize: 11,
            unselectedFontSize: 11,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.menu_book_rounded), label: 'Tuitions'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.verified_rounded), label: 'Demo'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.groups_rounded), label: 'Guardians'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.account_balance_wallet_rounded),
                  label: 'Payments'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.person_rounded), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }

  /// Confirms before the app closes on a back-press from the Dashboard tab.
  Future<bool> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Exit app?'),
        content: const Text('Do you want to close BDTuition?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }
}
