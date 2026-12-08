import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';
import '../../widgets/no_app_access.dart';

/// Create or edit a tuition from the app.
///
/// Create always makes a New lead; the server never lets this form set
/// a status (Booked is set automatically on assignment, Cancelled only
/// on admin cancel approval), and the tuition code is never edited
/// here — the Manage website owns the zone-based codes, so a new
/// tuition gets a placeholder code the web panel can fix.
///
/// Guardian phone: on CREATE the staff member types the new lead's
/// number (intake flow). On EDIT the stored number is NEVER shown —
/// the field starts blank, and a new number is sent only if staff
/// type one; leaving it blank leaves the stored number unchanged.
class StaffTuitionFormScreen extends StatefulWidget {
  /// Null = create a new tuition; a map = edit that tuition.
  final Map<String, dynamic>? tuition;

  const StaffTuitionFormScreen({super.key, this.tuition});

  @override
  State<StaffTuitionFormScreen> createState() =>
      _StaffTuitionFormScreenState();
}

class _StaffTuitionFormScreenState extends State<StaffTuitionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _classCtrl;
  late final TextEditingController _mediumCtrl;
  late final TextEditingController _subjectsCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _salaryCtrl;
  late final TextEditingController _universityCtrl;
  late final TextEditingController _requirementCtrl;
  bool _saving = false;

  /// True when editing a tuition that already has a stored guardian
  /// number (shown only as a hint — the number itself is never shown).
  late final bool _hasStoredPhone;

  bool get _isEdit => widget.tuition != null;

  @override
  void initState() {
    super.initState();
    final t = widget.tuition ?? {};
    String v(dynamic x) => (x ?? '').toString();
    _nameCtrl = TextEditingController(
        text: v(t['gurdian_name'] ?? t['guardian_name']));
    // NEVER pre-fill the stored guardian phone on edit: staff must
    // not see it. Blank on edit; typed fresh on create (intake).
    _hasStoredPhone = _isEdit &&
        v(t['gurdian_number'] ?? t['guardian_number'] ?? t['phone'])
            .trim()
            .isNotEmpty;
    _phoneCtrl = TextEditingController();
    _classCtrl = TextEditingController(text: v(t['class']));
    _mediumCtrl = TextEditingController(text: v(t['medium']));
    _subjectsCtrl = TextEditingController(
        text: v(t['prefered_subjects'] ?? t['subjects']));
    _cityCtrl = TextEditingController(text: v(t['city']));
    _areaCtrl = TextEditingController(text: v(t['area']));
    _addressCtrl = TextEditingController(
        text: v(t['tuition_address'] ?? t['address']));
    _salaryCtrl = TextEditingController(text: v(t['salary']));
    _universityCtrl = TextEditingController(text: v(
        t['preferred_university'] ?? t['prefered_university']));
    _requirementCtrl = TextEditingController(
        text: v(t['tutor_requirement'] ?? t['other_requirements']));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _classCtrl.dispose();
    _mediumCtrl.dispose();
    _subjectsCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _addressCtrl.dispose();
    _salaryCtrl.dispose();
    _universityCtrl.dispose();
    _requirementCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!Provider.of<StaffProvider>(context, listen: false)
        .hasPermission(
            _isEdit ? 'app.tuition_edit' : 'app.tuition_create')) {
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final data = <String, dynamic>{
      'gurdian_name': _nameCtrl.text.trim(),
      'class': _classCtrl.text.trim(),
      'medium': _mediumCtrl.text.trim(),
      'prefered_subjects': _subjectsCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'area': _areaCtrl.text.trim(),
      'tuition_address': _addressCtrl.text.trim(),
      'salary': _salaryCtrl.text.trim(),
      'preferred_university': _universityCtrl.text.trim(),
      'tutor_requirement': _requirementCtrl.text.trim(),
    };
    // Guardian phone: on create it is required (validator) and sent.
    // On edit it is sent ONLY when staff typed a new number; a blank
    // field — or a masked placeholder, which can arrive if the stored
    // value was ever masked upstream — leaves the stored number
    // untouched (the key is omitted, not sent empty).
    final typedPhone = _phoneCtrl.text.trim();
    if (!_isEdit || (typedPhone.isNotEmpty && !isMaskedPhone(typedPhone))) {
      data['gurdian_number'] = typedPhone;
    }
    final Map<String, dynamic> res;
    if (_isEdit) {
      final id = widget.tuition!['id'];
      res = await staff.updateTuition(
          id is int ? id : int.tryParse('$id') ?? 0, data);
    } else {
      res = await staff.createTuition(data);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Saved' : 'Could not save the tuition')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canSave = staff.hasPermission(
        _isEdit ? 'app.tuition_edit' : 'app.tuition_create');
    if (!canSave) {
      return Scaffold(
        appBar:
            AppBar(title: Text(_isEdit ? 'Edit Tuition' : 'New Tuition')),
        body: const Center(child: NoAppAccessNote()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Tuition' : 'New Tuition')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionHeader(
                eyebrow: 'Tuition',
                title: 'Tuition Details',
                subtitle: 'Created as a New lead. Status is set by the '
                    'office flow, never by hand.'),
            const SizedBox(height: AppTheme.gapMd),
            TextFormField(
              controller: _nameCtrl,
              decoration:
                  const InputDecoration(labelText: 'Guardian name *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              decoration: InputDecoration(
                labelText: _isEdit ? 'Guardian phone' : 'Guardian phone *',
                hintText: _isEdit && _hasStoredPhone
                    ? 'Hidden — leave blank to keep the stored number, or type a new number to change it'
                    : null,
              ),
              keyboardType: TextInputType.phone,
              validator: (v) => _isEdit
                  ? null
                  : (v == null || v.trim().isEmpty)
                      ? 'Required'
                      : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _classCtrl,
              decoration: const InputDecoration(labelText: 'Class'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mediumCtrl,
              decoration: const InputDecoration(
                  labelText: 'Medium (Bangla / English)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _subjectsCtrl,
              decoration:
                  const InputDecoration(labelText: 'Preferred subjects'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _areaCtrl,
                    decoration: const InputDecoration(labelText: 'Area'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressCtrl,
              decoration:
                  const InputDecoration(labelText: 'Tuition address'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _salaryCtrl,
              decoration: const InputDecoration(labelText: 'Salary (৳)'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _universityCtrl,
              decoration: const InputDecoration(
                  labelText: 'Preferred university'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _requirementCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Guardian requirement'),
            ),
            const SizedBox(height: AppTheme.gapXl),
            LoadingButton(
              label: _isEdit ? 'Save Changes' : 'Create Tuition',
              loading: _saving,
              onPressed: _save,
              icon: Icons.check_circle_outline,
            ),
          ],
        ),
      ),
    );
  }
}
