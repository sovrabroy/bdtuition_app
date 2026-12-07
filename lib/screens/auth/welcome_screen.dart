import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../../widgets/premium.dart';
import '../tuitions/public_tuitions_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import '../guardian/guardian_login_screen.dart';
import '../staff/staff_login_screen.dart';

/// First screen a logged-out user sees.
///
/// Mirrors the website landing: pick a role before signing in.
///   - "Hire a Tutor"    -> Guardian side (parents looking for a tutor)
///   - "Become a Tutor"  -> Teacher register
///   - "Sign In"         -> existing Teacher login
///
/// This only ADDS an entry point; the existing teacher flow is untouched.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  void initState() {
    super.initState();
    // Pull the public available-tuition count so we can show it below the
    // Sign In button. Needs no auth token.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TuitionProvider>(context, listen: false).loadTuitionCount();
    });
  }

  void _go(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => screen),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.sageSoft, AppTheme.backgroundColor],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.pagePadding,
              vertical: AppTheme.gapXxl,
            ),
            child: FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppTheme.gapXl),
                  // App logo. Falls back to the old icon+text if the image
                  // asset is missing, so the screen never breaks.
                  Image.asset(
                    'assets/logo.png',
                    height: 104,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Column(
                      children: const [
                        Icon(Icons.school, size: 60, color: AppTheme.primaryColor),
                        SizedBox(height: 12),
                        Text(
                          'BDTuition',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTheme.gapXl),
                  const Center(child: Eyebrow('The Academy')),
                  const SizedBox(height: AppTheme.gapMd),
                  Text(
                    'Hire the right tutor today',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppTheme.gapSm),
                  Text(
                    'One-on-one lessons with verified tutors across Bangladesh.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppTheme.gapXxl),

                  // Role choices as two clear paths.
                  _RoleTile(
                    icon: Icons.search_rounded,
                    title: 'Hire a Tutor',
                    subtitle: 'Find a verified tutor near you',
                    onTap: () => _go(const GuardianLoginScreen()),
                  ),
                  const SizedBox(height: AppTheme.gapMd),
                  _RoleTile(
                    icon: Icons.school_rounded,
                    title: 'Become a Tutor',
                    subtitle: 'Apply and get matched with students',
                    onTap: () => _go(const RegisterScreen()),
                  ),
                  const SizedBox(height: AppTheme.gapMd),
                  _RoleTile(
                    icon: Icons.headset_mic_rounded,
                    title: 'Staff Login',
                    subtitle: 'Work leads and call guardians',
                    onTap: () => _go(const StaffLoginScreen()),
                  ),
                  const SizedBox(height: AppTheme.gapXl),

                  // Sign In (teacher login) — the primary action for returning
                  // teachers.
                  ElevatedButton(
                    onPressed: () => _go(const LoginScreen()),
                    child: const Text('Sign In'),
                  ),

                  const SizedBox(height: AppTheme.gapXl),
                  const HairlineDivider(),
                  const SizedBox(height: AppTheme.gapLg),

                  // Available-tuition count + View All button. Works logged-out
                  // so guardians/teachers can browse before signing in.
                  Consumer<TuitionProvider>(
                    builder: (context, tp, _) {
                      final count = tp.availableCount;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 17,
                                color: AppTheme.gold,
                              ),
                              const SizedBox(width: AppTheme.gapSm),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: count != null ? '$count ' : '',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: AppTheme.forest,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: 'tuitions available now',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTheme.gapMd),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _go(const PublicTuitionsScreen()),
                            icon: const Icon(Icons.list_alt_rounded, size: 18),
                            label: const Text('View All Tuitions'),
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: AppTheme.gapXl),
                  Text(
                    'Verified tutors  •  Trusted by guardians',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: AppTheme.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A single tappable role path on the welcome screen: icon chip, title,
/// one-line description and a chevron.
class _RoleTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _RoleTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PremiumCard(
      elevated: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.sageSoft,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: Icon(icon, color: AppTheme.forest, size: 24),
          ),
          const SizedBox(width: AppTheme.gapLg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 15, color: AppTheme.muted),
        ],
      ),
    );
  }
}
