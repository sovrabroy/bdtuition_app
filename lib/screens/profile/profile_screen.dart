import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../config/api_config.dart';
import '../../config/bd_locations.dart';
import '../../providers/teacher_provider.dart';
import '../../widgets/premium.dart';
import '../../widgets/support_section.dart';
import '../auth/register_screen.dart'
    show
        kExpectedMediums,
        kExpectedSalaryRanges,
        kExpectedClasses,
        kExpectedSubjectGroups;
import '../teacher/report_screen.dart';
import '../teacher/refund_screen.dart';
import '../teacher/verification_payment_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  bool _isSaving = false;

  // Tuition-preference options are shared with the registration screen so a
  // value saved at registration reloads cleanly here (and vice-versa).
  static const List<String> kClassOptions = kExpectedClasses;
  static const Map<String, List<String>> kSubjectGroups = kExpectedSubjectGroups;
  static const List<String> kMediumOptions = kExpectedMediums;
  static const List<String> kSalaryOptions = kExpectedSalaryRanges;

  static const List<String> kDaysOptions = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
  ];

  // Academic year options (same set used on the registration screen).
  static const List<String> kAcademicYearOptions = [
    '1st year',
    '2nd year',
    '3rd year',
    '4th year',
    '5th year/Masters',
    'Completed',
  ];

  // Selected values for the Tuition Preferences dropdowns.
  final List<String> _expectedClasses = [];
  final List<String> _expectedSubjects = [];
  String? _expectedMedium;
  String? _maxDaysPerWeek;
  String? _minSalary;

  // Location (editable): city/district, single living area, and one-or-more
  // expected tuition areas.
  String? _city;
  String? _area;
  final List<String> _expectedAreas = [];

  // Selected academic year for the Education section.
  String? _academicYear;

  // SSC / HSC group selections (groups are hardcoded; GPA is typed manually).
  String? _sscGroup;
  String? _hscGroup;

  // Editable field controllers
  final _departmentController = TextEditingController();
  final _sscGpaController = TextEditingController();
  final _hscGpaController = TextEditingController();
  final _schoolNameController = TextEditingController();
  final _collegeNameController = TextEditingController();
  final _universityNameController = TextEditingController();
  final _presentAddressController = TextEditingController();
  final _permanentAddressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TeacherProvider>(context, listen: false).loadProfile();
    });
  }

  void _populateControllers(Map<String, dynamic> profile) {
    // Seed dropdowns from saved values. Only accept a value that is one of the
    // known options (so old free-text data doesn't break the dropdown).
    _expectedMedium = _matchOption(profile['expected_medium'], kMediumOptions);
    _maxDaysPerWeek = _matchOption(
        profile['day_per_week']?.toString(), kDaysOptions);
    _minSalary =
        _matchOption(profile['expected_salary']?.toString(), kSalaryOptions);

    _expectedClasses
      ..clear()
      ..addAll(
        (profile['expected_class']?.toString() ?? '')
            .split(',')
            .map((s) => s.trim())
            .where((s) => kClassOptions.contains(s)),
      );

    final allSubjects =
        kSubjectGroups.values.expand((s) => s).toSet().toList();
    _expectedSubjects
      ..clear()
      ..addAll(
        (profile['expected_subject']?.toString() ?? '')
            .split(',')
            .map((s) => s.trim())
            .where((s) => allSubjects.contains(s)),
      );

    _departmentController.text =
        profile['department_name'] ?? profile['department'] ?? '';
    _academicYear = _matchOption(
        profile['academic_year']?.toString(), kAcademicYearOptions);

    _sscGroup = _matchOption(profile['ssc_group']?.toString(), kAcademicGroups);
    _hscGroup = _matchOption(profile['hsc_group']?.toString(), kAcademicGroups);
    _sscGpaController.text = profile['ssc_gpa']?.toString() ?? '';
    _hscGpaController.text = profile['hsc_gpa']?.toString() ?? '';

    _schoolNameController.text = profile['school_name'] ?? '';
    _collegeNameController.text = profile['college_name'] ?? '';
    _universityNameController.text = profile['university_name'] ?? '';
    _presentAddressController.text = profile['present_address'] ?? '';
    _permanentAddressController.text = profile['permanent_address'] ?? '';

    // Location: city must be a known district, otherwise leave unset so the
    // dropdown doesn't crash on a stray value. Area/expected areas are seeded
    // only if they belong to the chosen city's area list.
    _city = _matchOption(profile['city']?.toString(), kBdDistricts);
    final cityAreas = kBdAreasFor(_city);
    _area = _matchOption(profile['area']?.toString(), cityAreas);
    _expectedAreas
      ..clear()
      ..addAll(
        (profile['expected_area']?.toString() ?? '')
            .split(',')
            .map((s) => s.trim())
            .where((s) => cityAreas.contains(s)),
      );
  }

  /// Returns [value] only if it exactly matches one of [options], else null.
  String? _matchOption(String? value, List<String> options) {
    if (value == null) return null;
    final v = value.trim();
    return options.contains(v) ? v : null;
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);

    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final data = {
      'city': _city ?? '',
      'area': _area ?? '',
      'expected_area': _expectedAreas.join(', '),
      'expected_class': _expectedClasses.join(', '),
      'expected_subject': _expectedSubjects.join(', '),
      'expected_medium': _expectedMedium ?? '',
      'day_per_week': _maxDaysPerWeek ?? '',
      'expected_salary': _minSalary ?? '',
      'department_name': _departmentController.text.trim(),
      'academic_year': _academicYear ?? '',
      'ssc_group': _sscGroup ?? '',
      'ssc_gpa': _sscGpaController.text.trim(),
      'hsc_group': _hscGroup ?? '',
      'hsc_gpa': _hscGpaController.text.trim(),
      'school_name': _schoolNameController.text.trim(),
      'college_name': _collegeNameController.text.trim(),
      'university_name': _universityNameController.text.trim(),
      'present_address': _presentAddressController.text.trim(),
      'permanent_address': _permanentAddressController.text.trim(),
    };

    final success = await provider.updateProfile(data);

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (success) _isEditing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Profile updated successfully!'
              : (provider.error ?? 'Failed to update profile'),
        ),
        backgroundColor: success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  @override
  void dispose() {
    _departmentController.dispose();
    _sscGpaController.dispose();
    _hscGpaController.dispose();
    _schoolNameController.dispose();
    _collegeNameController.dispose();
    _universityNameController.dispose();
    _presentAddressController.dispose();
    _permanentAddressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TeacherProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.profileData == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final profile = provider.profileData;
        if (profile == null) {
          return ErrorStateView(
            message: provider.error ?? 'We couldn\'t load your profile.',
            onRetry: () => provider.loadProfile(),
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.loadProfile(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Profile header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                    boxShadow: AppTheme.heroShadow,
                  ),
                  child: Column(
                    children: [
                      Builder(builder: (context) {
                        final photoUrl = ApiConfig.resolveImageUrl(
                            profile['personal_photo'] ??
                                profile['photo'] ??
                                profile['image'] ??
                                profile['avatar']);
                        // Avatar sits inside a soft translucent ring for a more
                        // considered, premium framing.
                        return Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.12),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.35),
                              width: 1.5,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 44,
                            backgroundColor: Colors.white24,
                            backgroundImage: photoUrl != null
                                ? NetworkImage(photoUrl)
                                : null,
                            child: photoUrl == null
                                ? const Icon(Icons.person,
                                    size: 44, color: Colors.white)
                                : null,
                          ),
                        );
                      }),
                      const SizedBox(height: 14),
                      Text(
                        profile['teacher_name'] ?? 'N/A',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Teacher code as a quiet monospaced-feel chip.
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.14),
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusSm),
                        ),
                        child: Text(
                          'ID · ${profile['teacher_code'] ?? 'N/A'}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _StatusBadge(status: profile['status']?.toString()),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Edit mode toggle
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      if (!_isEditing) {
                        _populateControllers(profile);
                      }
                      setState(() => _isEditing = !_isEditing);
                    },
                    icon: Icon(_isEditing ? Icons.close : Icons.edit_outlined,
                        size: 18),
                    label: Text(_isEditing ? 'Cancel' : 'Edit Profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          _isEditing ? AppTheme.errorColor : AppTheme.forest,
                      side: BorderSide(
                        color: (_isEditing
                                ? AppTheme.errorColor
                                : AppTheme.forest)
                            .withOpacity(0.35),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMd),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(height: 4),

                // Personal Information (read-only)
                _SectionCard(
                  title: 'Personal Information',
                  icon: Icons.badge_outlined,
                  children: [
                    _InfoRow('Name', profile['teacher_name'] ?? 'N/A'),
                    _InfoRow('Phone', profile['phone_number'] ?? 'N/A'),
                    _InfoRow('Email', profile['email'] ?? 'N/A'),
                    _InfoRow('Gender', profile['gender'] ?? 'N/A'),
                    _InfoRow(
                        'Date of Birth', profile['date_of_birth'] ?? 'N/A'),
                    _InfoRow(
                        'National ID', profile['national_id'] ?? 'N/A'),
                  ],
                ),
                const SizedBox(height: 12),

                // Location (editable)
                _SectionCard(
                  title: 'Location',
                  icon: Icons.place_outlined,
                  children: _isEditing
                      ? [
                          _DropdownField(
                            label: 'City / District',
                            value: _city,
                            options: kBdDistricts,
                            onChanged: (v) => setState(() {
                              _city = v;
                              // Reset area selections when the city changes so
                              // stale areas from another district don't linger.
                              _area = null;
                              _expectedAreas.clear();
                            }),
                          ),
                          _DropdownField(
                            label: 'Living Area',
                            value: _area,
                            options: kBdAreasFor(_city),
                            onChanged: (v) => setState(() => _area = v),
                          ),
                          _MultiSelectChips(
                            label: 'Expected Tuition Areas',
                            options: kBdAreasFor(_city),
                            selected: _expectedAreas,
                            onChanged: () => setState(() {}),
                          ),
                        ]
                      : [
                          _InfoRow('City', profile['city'] ?? 'N/A'),
                          _InfoRow('Living Area', profile['area'] ?? 'N/A'),
                          _InfoRow('Expected Areas',
                              profile['expected_area'] ?? 'N/A'),
                        ],
                ),
                const SizedBox(height: 12),

                // Address (editable)
                _SectionCard(
                  title: 'Address',
                  icon: Icons.home_outlined,
                  children: _isEditing
                      ? [
                          _EditableField(
                            label: 'Present Address',
                            controller: _presentAddressController,
                          ),
                          _EditableField(
                            label: 'Permanent Address',
                            controller: _permanentAddressController,
                          ),
                        ]
                      : [
                          _InfoRow('Present Address',
                              profile['present_address'] ?? 'N/A'),
                          _InfoRow('Permanent Address',
                              profile['permanent_address'] ?? 'N/A'),
                        ],
                ),
                const SizedBox(height: 12),

                // Education (editable)
                _SectionCard(
                  title: 'Education',
                  icon: Icons.school_outlined,
                  children: _isEditing
                      ? [
                          _EditableField(
                            label: 'School Name',
                            controller: _schoolNameController,
                          ),
                          _EditableField(
                            label: 'College Name',
                            controller: _collegeNameController,
                          ),
                          _EditableField(
                            label: 'University Name',
                            controller: _universityNameController,
                          ),
                          _EditableField(
                            label: 'Department',
                            controller: _departmentController,
                          ),
                          _DropdownField(
                            label: 'Academic Year',
                            value: _academicYear,
                            options: kAcademicYearOptions,
                            onChanged: (v) =>
                                setState(() => _academicYear = v),
                          ),
                          _DropdownField(
                            label: 'SSC/O Level Group',
                            value: _sscGroup,
                            options: kAcademicGroups,
                            onChanged: (v) => setState(() => _sscGroup = v),
                          ),
                          _EditableField(
                            label: 'SSC/O Level GPA',
                            controller: _sscGpaController,
                          ),
                          _DropdownField(
                            label: 'HSC/A Level Group',
                            value: _hscGroup,
                            options: kAcademicGroups,
                            onChanged: (v) => setState(() => _hscGroup = v),
                          ),
                          _EditableField(
                            label: 'HSC/A Level GPA',
                            controller: _hscGpaController,
                          ),
                        ]
                      : [
                          _InfoRow('School',
                              profile['school_name'] ?? 'N/A'),
                          _InfoRow('College',
                              profile['college_name'] ?? 'N/A'),
                          _InfoRow('University',
                              profile['university_name'] ?? 'N/A'),
                          _InfoRow(
                              'Department',
                              profile['department_name'] ??
                                  profile['department'] ??
                                  'N/A'),
                          _InfoRow('Academic Year',
                              profile['academic_year'] ?? 'N/A'),
                          _InfoRow('SSC/O Level Group',
                              profile['ssc_group'] ?? 'N/A'),
                          _InfoRow('SSC/O Level GPA',
                              profile['ssc_gpa']?.toString() ?? 'N/A'),
                          _InfoRow('HSC/A Level Group',
                              profile['hsc_group'] ?? 'N/A'),
                          _InfoRow('HSC/A Level GPA',
                              profile['hsc_gpa']?.toString() ?? 'N/A'),
                        ],
                ),
                const SizedBox(height: 12),

                // Tuition Preferences (editable)
                _SectionCard(
                  title: 'Tuition Preferences',
                  icon: Icons.tune_rounded,
                  children: _isEditing
                      ? [
                          _MultiSelectChips(
                            label: 'Expected Class',
                            options: kClassOptions,
                            selected: _expectedClasses,
                            onChanged: () => setState(() {}),
                          ),
                          _SubjectPicker(
                            selected: _expectedSubjects,
                            groups: kSubjectGroups,
                            onChanged: () => setState(() {}),
                          ),
                          _DropdownField(
                            label: 'Expected Medium',
                            value: _expectedMedium,
                            options: kMediumOptions,
                            onChanged: (v) =>
                                setState(() => _expectedMedium = v),
                          ),
                          _DropdownField(
                            label: 'Maximum Days Per Week',
                            value: _maxDaysPerWeek,
                            options: kDaysOptions,
                            onChanged: (v) =>
                                setState(() => _maxDaysPerWeek = v),
                          ),
                          _DropdownField(
                            label: 'Expected Salary',
                            value: _minSalary,
                            options: kSalaryOptions,
                            onChanged: (v) => setState(() => _minSalary = v),
                          ),
                        ]
                      : [
                          _InfoRow('Expected Class',
                              profile['expected_class'] ?? 'N/A'),
                          _InfoRow('Expected Subject',
                              profile['expected_subject'] ?? 'N/A'),
                          _InfoRow('Expected Medium',
                              profile['expected_medium'] ?? 'N/A'),
                          _InfoRow('Max Days Per Week',
                              '${profile['day_per_week'] ?? 'N/A'}'),
                          _InfoRow('Expected Salary',
                              '৳${profile['expected_salary'] ?? 'N/A'}'),
                        ],
                ),
                const SizedBox(height: 20),

                // Save button
                if (_isEditing)
                  LoadingButton(
                    label: 'Save Changes',
                    loading: _isSaving,
                    onPressed: _saveProfile,
                    icon: Icons.save,
                  ),

                // Reports / refunds / verification payment (audit items
                // 16–17). Hidden while editing so the form stays focused.
                if (!_isEditing) ...[
                  _SectionCard(
                    title: 'Reports & Payments',
                    icon: Icons.receipt_long_rounded,
                    children: [
                      _NavRow(
                        icon: Icons.report_outlined,
                        label: 'Reports',
                        subtitle: 'Report a problem with a tuition',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ReportScreen()),
                        ),
                      ),
                      _NavRow(
                        icon: Icons.replay_rounded,
                        label: 'Refunds',
                        subtitle: 'Request a refund for a tuition',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RefundScreen()),
                        ),
                      ),
                      _NavRow(
                        icon: Icons.verified_rounded,
                        label: 'Verification Payment',
                        subtitle: 'Pay the fee to verify your account',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  const VerificationPaymentScreen()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // Support + privacy policy. Hidden while editing so the form
                // stays focused; always available in the read-only view.
                if (!_isEditing) ...[
                  const SupportSection(),
                  const SizedBox(height: 14),
                  const AppVersionLine(),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'active':
      case 'approved':
        return AppTheme.successColor;
      case 'pending':
        return AppTheme.warningColor;
      case 'rejected':
      case 'banned':
        return AppTheme.errorColor;
      default:
        return AppTheme.muted;
    }
  }
}

/// Status pill shown on the profile header.
class _StatusBadge extends StatelessWidget {
  final String? status;
  const _StatusBadge({this.status});

  Color _dotColor(String? s) {
    switch (s?.toLowerCase()) {
      case 'active':
      case 'approved':
        return const Color(0xFF7BE0A6);
      case 'pending':
        return AppTheme.accentColor;
      case 'rejected':
      case 'banned':
        return const Color(0xFFFF9B8A);
      default:
        return Colors.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = (status ?? '').trim();
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: _dotColor(status),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData? icon;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.children,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.all(AppTheme.gapLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppTheme.sageSoft,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Icon(icon, size: 17, color: AppTheme.forest),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(child: Eyebrow(title)),
            ],
          ),
          const SizedBox(height: AppTheme.gapSm),
          const HairlineDivider(),
          const SizedBox(height: AppTheme.gapMd),
          ...children,
        ],
      ),
    );
  }
}

/// A tappable row inside a [_SectionCard] that navigates to another screen
/// (Reports / Refunds / Verification Payment).
class _NavRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppTheme.forest),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppTheme.slate)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 20, color: AppTheme.muted),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: AppTheme.ink,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditableField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final String? prefix;

  const _EditableField({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.prefix,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixText: prefix,
          isDense: true,
        ),
      ),
    );
  }
}

/// A single-choice dropdown backed by a fixed list of options.
class _DropdownField extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  const _DropdownField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
        ),
        items: options
            .map((o) => DropdownMenuItem(value: o, child: Text(o)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }
}

/// A grouped multi-select for subjects. A tutor can pick several subjects
/// across the Common / Science / Commerce / Arts / Special groups.
class _SubjectPicker extends StatelessWidget {
  final List<String> selected;
  final Map<String, List<String>> groups;
  final VoidCallback onChanged;

  const _SubjectPicker({
    required this.selected,
    required this.groups,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Expected Subject',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(
                entry.key,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: entry.value.map((subject) {
                final isSelected = selected.contains(subject);
                return FilterChip(
                  label: Text(subject, style: const TextStyle(fontSize: 12)),
                  selected: isSelected,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (val) {
                    if (val) {
                      if (!selected.contains(subject)) selected.add(subject);
                    } else {
                      selected.remove(subject);
                    }
                    onChanged();
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

/// A flat multi-select chip list (e.g. Expected Class). Mirrors the
/// registration screen's multi-select so values round-trip cleanly.
class _MultiSelectChips extends StatelessWidget {
  final String label;
  final List<String> options;
  final List<String> selected;
  final VoidCallback onChanged;

  const _MultiSelectChips({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: options.map((option) {
              final isSelected = selected.contains(option);
              return FilterChip(
                label: Text(option, style: const TextStyle(fontSize: 12)),
                selected: isSelected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (val) {
                  if (val) {
                    if (!selected.contains(option)) selected.add(option);
                  } else {
                    selected.remove(option);
                  }
                  onChanged();
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
