import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_home_screen.dart';

/// Staff login. ONE login for BOTH staff groups — Manage staff
/// (agents/admin, the main staff) and Call staff — with their existing
/// website credentials (username/email/phone + password). The app
/// creates NO staff account and stores NO password. Until the staff
/// backend is deployed (staff_backend/) the API answers 404 and the
/// error is shown honestly.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final ok = await staff.login(
      _loginCtrl.text.trim(),
      _passwordCtrl.text,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const StaffHomeScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(staff.error ?? 'Login failed'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Staff Sign In')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(
                        color: AppTheme.sageSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.headset_mic_rounded,
                          size: 36, color: AppTheme.forest),
                    ),
                  ),
                  const SizedBox(height: AppTheme.gapXl),
                  const Center(child: Eyebrow('For BDTuition Staff')),
                  const SizedBox(height: AppTheme.gapMd),
                  Text(
                    'Staff panel',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppTheme.gapSm),
                  Text(
                    'Sign in with your staff account — Manage staff '
                    '(agents / admin) and Call staff both use this one '
                    'login — to work leads, call guardians and see '
                    'assignments.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 36),
                  TextFormField(
                    controller: _loginCtrl,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(
                      labelText: 'Username, Email or Phone',
                      prefixIcon: Icon(Icons.person_outline),
                      hintText: 'Your staff username',
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 24),
                  Consumer<StaffProvider>(
                    builder: (context, staff, _) {
                      return LoadingButton(
                        label: 'Sign In',
                        loading: staff.isLoading,
                        onPressed: _handleLogin,
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'No staff account? Ask the BDTuition admin to create one '
                    'in the Manage panel (agent) or the call panel — staff '
                    'accounts are not created from this app.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.slate, fontSize: 13),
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
