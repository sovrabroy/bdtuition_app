import 'package:flutter/material.dart';
import '../config/theme.dart';

/// The honest "no access" copy used everywhere App Permissions hide
/// a feature: the admin grants access in the Manage panel, not in
/// the app.
const String noAppAccessMessage =
    'You have no app access yet — ask the admin to grant App Permissions in the Manage panel.';

/// Small centred note for a screen (or section) that is empty because
/// the staff member lacks the permission for its actions.
class NoAppAccessNote extends StatelessWidget {
  const NoAppAccessNote({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline, size: 32, color: AppTheme.muted),
          SizedBox(height: 8),
          Text(
            noAppAccessMessage,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slate, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Full-screen state for a staff member with no app permissions at
/// all: the message plus a log-out button.
class NoAppAccessScreen extends StatelessWidget {
  final VoidCallback onLogout;

  const NoAppAccessScreen({super.key, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Staff Panel')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline,
                  size: 48, color: AppTheme.muted),
              const SizedBox(height: 16),
              const Text(
                'No app access yet',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                noAppAccessMessage,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.slate, fontSize: 14),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onLogout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
