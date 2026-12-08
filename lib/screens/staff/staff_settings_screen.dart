import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../../widgets/no_app_access.dart';

/// Settings (M37 + M38): edit the logged-in staff member's own
/// profile (name / phone / extension — never username, password,
/// status or role) and the office WhatsApp numbers
/// (phone_number / whatsapp_number from the website's settings).
/// When the server has no settings table yet, the WhatsApp section
/// says so honestly instead of faking a save.
class StaffSettingsScreen extends StatefulWidget {
  const StaffSettingsScreen({super.key});

  @override
  State<StaffSettingsScreen> createState() => _StaffSettingsScreenState();
}

class _StaffSettingsScreenState extends State<StaffSettingsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _extensionCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _officePhoneCtrl;
  bool _savingProfile = false;
  bool _savingWhatsapp = false;

  @override
  void initState() {
    super.initState();
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final s = staff.staff ?? {};
    _nameCtrl = TextEditingController(text: (s['name'] ?? '').toString());
    _phoneCtrl = TextEditingController(
        text: (s['phone_number'] ?? s['phone'] ?? '').toString());
    _extensionCtrl =
        TextEditingController(text: (s['extension'] ?? '').toString());
    _whatsappCtrl = TextEditingController(
        text: (staff.settings['whatsapp_number'] ?? '').toString());
    _officePhoneCtrl = TextEditingController(
        text: (staff.settings['phone_number'] ?? '').toString());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadSettings();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _extensionCtrl.dispose();
    _whatsappCtrl.dispose();
    _officePhoneCtrl.dispose();
    super.dispose();
  }

  void _snack(String message, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .updateOwnProfile({
      'name': _nameCtrl.text.trim(),
      'phone_number': _phoneCtrl.text.trim(),
      'extension': _extensionCtrl.text.trim(),
    });
    if (!mounted) return;
    setState(() => _savingProfile = false);
    _snack((res['message'] ?? 'Could not save the profile').toString(),
        ok: res['success'] == true);
  }

  Future<void> _saveWhatsapp() async {
    setState(() => _savingWhatsapp = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final r1 = await staff.updateSetting(
        'whatsapp_number', _whatsappCtrl.text.trim());
    final r2 = await staff.updateSetting(
        'phone_number', _officePhoneCtrl.text.trim());
    if (!mounted) return;
    setState(() => _savingWhatsapp = false);
    final ok = r1['success'] == true && r2['success'] == true;
    _snack(
        ok
            ? 'WhatsApp settings saved.'
            : ((r1['message'] ?? r2['message'] ?? 'Could not save').toString()),
        ok: ok);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          final canEditProfile = staff.hasPermission('app.profile_edit');
          final canSettings = staff.hasPermission('app.settings');
          // Keep the WhatsApp fields in sync when the server values
          // arrive after the first build.
          final wa = (staff.settings['whatsapp_number'] ?? '').toString();
          final op = (staff.settings['phone_number'] ?? '').toString();
          if (_whatsappCtrl.text != wa && wa.isNotEmpty) {
            _whatsappCtrl.text = wa;
          }
          if (_officePhoneCtrl.text != op && op.isNotEmpty) {
            _officePhoneCtrl.text = op;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!canEditProfile && !canSettings)
                const NoAppAccessNote(),
              const SectionHeader(
                  eyebrow: 'Profile', title: 'My Profile'),
              const SizedBox(height: AppTheme.gapMd),
              PremiumCard(
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _extensionCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Extension (for Issabel calls)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (canEditProfile)
                      LoadingButton(
                        label: _savingProfile ? 'Saving…' : 'Save Profile',
                        loading: _savingProfile,
                        onPressed: _savingProfile ? null : _saveProfile,
                        icon: Icons.save_outlined,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.gapXl),
              const SectionHeader(
                  eyebrow: 'WhatsApp', title: 'Office WhatsApp'),
              const SizedBox(height: AppTheme.gapMd),
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!staff.settingsAvailable &&
                        !staff.settingsLoading)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'No settings table was found on the server yet — saving will fail until the office sets it up.',
                          style: TextStyle(
                              color: AppTheme.slate, fontSize: 13),
                        ),
                      ),
                    TextField(
                      controller: _whatsappCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp number',
                        hintText: 'e.g. 01712345678',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _officePhoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Office phone number',
                        hintText: 'Shown in the tuition copy / SMS text',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (canSettings)
                      LoadingButton(
                        label:
                            _savingWhatsapp ? 'Saving…' : 'Save WhatsApp',
                        loading: _savingWhatsapp,
                        onPressed:
                            _savingWhatsapp ? null : _saveWhatsapp,
                        icon: Icons.save_outlined,
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
