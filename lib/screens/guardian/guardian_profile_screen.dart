import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';
import '../auth/welcome_screen.dart';

/// Guardian profile: details from the guardian session (refreshed from the
/// server on open), with in-app editing (PUT /guardian/profile) for name,
/// email, city, area and address. The PHONE is read-only — the account is
/// linked to tuitions by phone number, so phone changes go through the
/// office.
class GuardianProfileScreen extends StatefulWidget {
  const GuardianProfileScreen({super.key});

  @override
  State<GuardianProfileScreen> createState() => _GuardianProfileScreenState();
}

class _GuardianProfileScreenState extends State<GuardianProfileScreen> {
  bool _editing = false;
  bool _saving = false;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _addressCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _emailCtrl = TextEditingController();
    _cityCtrl = TextEditingController();
    _areaCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GuardianProvider>(context, listen: false).loadProfile();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _startEditing(Map<String, dynamic> g) {
    _nameCtrl.text = (g['name'] ?? '').toString();
    _emailCtrl.text = (g['email'] ?? '').toString();
    _cityCtrl.text = (g['city'] ?? '').toString();
    _areaCtrl.text = (g['area'] ?? '').toString();
    _addressCtrl.text = (g['address'] ?? '').toString();
    setState(() => _editing = true);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final provider = Provider.of<GuardianProvider>(context, listen: false);
    final res = await provider.updateProfile({
      'name': _nameCtrl.text.trim(),
      'email': _emailCtrl.text.trim().isEmpty
          ? null
          : _emailCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'area': _areaCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text((res['message'] ?? 'Profile updated').toString()),
      ),
    );
    if (res['success'] == true) {
      setState(() => _editing = false);
    }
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
    await Provider.of<GuardianProvider>(context, listen: false).logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GuardianProvider>(
      builder: (context, guardian, _) {
        final g = guardian.guardian ?? {};
        return RefreshIndicator(
          onRefresh: guardian.loadProfile,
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
                      child: const Icon(Icons.person_outline,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('GUARDIAN',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4)),
                          const SizedBox(height: 3),
                          Text(
                            (g['name'] ?? 'Guardian').toString(),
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
              Row(
                children: [
                  const Expanded(
                    child: SectionHeader(
                        eyebrow: 'Account', title: 'My Details'),
                  ),
                  if (!_editing)
                    OutlinedButton.icon(
                      onPressed: () => _startEditing(g),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40)),
                    ),
                ],
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (_editing)
                _editForm()
              else
                PremiumCard(
                  child: Column(
                    children: [
                      _row(Icons.phone_outlined, 'Phone', g['phone']),
                      _row(Icons.email_outlined, 'Email', g['email']),
                      _row(Icons.location_city_outlined, 'City', g['city']),
                      _row(Icons.map_outlined, 'Area', g['area']),
                      _row(Icons.place_outlined, 'Address', g['address']),
                    ],
                  ),
                ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.error != null)
                ErrorStateView(
                    message: guardian.error!, onRetry: guardian.loadProfile),
              const SizedBox(height: AppTheme.gapXl),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log Out'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your phone number cannot be changed here — your account is linked to your tuitions by phone. To change it, please contact the BDTuition office.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.slate, fontSize: 13),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _editForm() {
    return PremiumCard(
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            _field(_nameCtrl, 'Name', Icons.person_outline,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null),
            const SizedBox(height: 12),
            _field(_emailCtrl, 'Email (optional)', Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return null;
                  return t.contains('@') ? null : 'Enter a valid email';
                }),
            const SizedBox(height: 12),
            _field(_cityCtrl, 'City', Icons.location_city_outlined),
            const SizedBox(height: 12),
            _field(_areaCtrl, 'Area', Icons.map_outlined),
            const SizedBox(height: 12),
            _field(_addressCtrl, 'Address', Icons.place_outlined,
                maxLines: 2),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _editing = false),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48)),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 48)),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
      ),
    );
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
