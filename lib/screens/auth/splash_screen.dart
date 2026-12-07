import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guardian_provider.dart';
import '../../providers/staff_provider.dart';
import 'welcome_screen.dart';
import '../dashboard/home_screen.dart';
import '../guardian/guardian_home_screen.dart';
import '../staff/staff_home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  /// Role-aware session restore. Each role keeps its own token, so more
  /// than one session can exist on the same phone; the priority is
  /// teacher -> guardian -> staff (the order the panels were built in).
  /// A logged-in guardian or staff member is taken straight to their own
  /// panel instead of being dropped back at Welcome.
  Future<void> _checkAuth() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final guardian = Provider.of<GuardianProvider>(context, listen: false);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    await Future.wait([
      auth.initialize(),
      guardian.initialize(),
      staff.initialize(),
    ]);

    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    Widget next;
    if (auth.isLoggedIn) {
      next = const HomeScreen();
    } else if (guardian.isLoggedIn) {
      next = const GuardianHomeScreen();
    } else if (staff.isLoggedIn) {
      next = const StaffHomeScreen();
    } else {
      next = const WelcomeScreen();
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => next),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, AppTheme.mist],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 18),
              // Gold hairline flourish.
              Container(
                width: 46,
                height: 3,
                decoration: BoxDecoration(
                  color: AppTheme.gold,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'BDTUITION',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                  color: AppTheme.slate,
                ),
              ),
              const Spacer(flex: 5),
              const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppTheme.forest,
                ),
              ),
              const SizedBox(height: 44),
            ],
          ),
        ),
      ),
    );
  }
}
