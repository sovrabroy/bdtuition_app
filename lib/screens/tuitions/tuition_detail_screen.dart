import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../../widgets/premium.dart';

class TuitionDetailScreen extends StatefulWidget {
  final int tuitionId;

  const TuitionDetailScreen({super.key, required this.tuitionId});

  @override
  State<TuitionDetailScreen> createState() => _TuitionDetailScreenState();
}

class _TuitionDetailScreenState extends State<TuitionDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TuitionProvider>(context, listen: false)
          .loadTuitionDetails(widget.tuitionId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tuition Details'),
      ),
      body: Consumer<TuitionProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.selectedTuition == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final tuition = provider.selectedTuition;
          if (tuition == null) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height * 0.7,
                ),
                child: Center(
                  child: ErrorStateView(
                    message: provider.error ??
                        'We couldn\'t load this tuition. Please try again.',
                    onRetry: () =>
                        provider.loadTuitionDetails(widget.tuitionId),
                  ),
                ),
              ),
            );
          }

          final headerLocation = [
            _pick(tuition, ['area', 'location']),
            _pick(tuition, ['city', 'district']),
          ].where((s) => s.isNotEmpty).join(', ');
          final headerSalary = _pick(tuition, ['salary', 'salary_amount']);

          return RefreshIndicator(
            onRefresh: () => provider.loadTuitionDetails(widget.tuitionId),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tuition code header
                  FadeIn(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppTheme.gapXl),
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusXl),
                        boxShadow: AppTheme.heroShadow,
                      ),
                      child: Column(
                        children: [
                          Text(
                            'TUITION CODE',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: AppTheme.gapXs),
                          Text(
                            tuition['tuition_code'] ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          if (headerLocation.isNotEmpty) ...[
                            const SizedBox(height: AppTheme.gapSm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.location_on_outlined,
                                    size: 16,
                                    color: Colors.white.withOpacity(0.85)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    headerLocation,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.85),
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: AppTheme.gapLg),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.25)),
                            ),
                            child: Text(
                              '৳${headerSalary.isEmpty ? '0' : headerSalary}/month',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Details sections. Each row uses _pick() so it works no
                  // matter which key name the API sends, and empty values are
                  // hidden instead of showing "N/A".
                  _SectionCard(
                    title: 'Tuition Information',
                    children: [
                      _row('Class', _pick(tuition, ['class', 'student_class'])),
                      _row('Subject',
                          _pick(tuition, ['subject', 'subjects', 'subject_name', 'prefered_subjects', 'preferred_subjects'])),
                      _row('Medium', _pick(tuition, ['medium', 'version'])),
                      _row('Days Per Week', _pick(tuition,
                          ['day_per_week', 'days_per_week', 'day', 'days'])),
                      _row('Time', _pick(tuition, [
                        'time',
                        'preferred_time',
                        'prefered_time',
                        'tuition_time',
                        'tution_time',
                        'class_time'
                      ])),
                      _row('Duration',
                          _pick(tuition, ['duration', 'class_duration', 'prefered_duration', 'preferred_duration'])),
                      _row('Category',
                          _pick(tuition, ['category', 'tuition_category'])),
                      _row('Curriculum',
                          _pick(tuition, ['curriculum', 'syllabus'])),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Salary & Fees',
                    children: [
                      _row('Salary',
                          _money(_pick(tuition, ['salary', 'salary_amount']))),
                      _row(
                          'Salary Range',
                          _pick(tuition,
                              ['salary_range', 'salary_from_to'])),
                      _row('Media Fee', _pick(tuition, [
                        'media_fee',
                        'media_commission',
                        'media',
                        'commission',
                        'media_charge'
                      ])),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Location',
                    children: [
                      _row('City', _pick(tuition, ['city', 'district'])),
                      _row('Area', _pick(tuition, ['area', 'location'])),
                      _addressRow(
                        'Address',
                        _pick(tuition, [
                          'address',
                          'full_address',
                          'tuition_address'
                        ]),
                        _pick(tuition, [
                          'area',
                          'location',
                        ]),
                        _pick(tuition, ['city', 'district']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Requirements',
                    children: [
                      _row(
                          'Preferred Gender',
                          _pick(tuition,
                              ['prefered_gender', 'preferred_gender', 'gender'])),
                      _row(
                          'Number of Students',
                          _pick(tuition,
                              ['number_of_students', 'no_of_students', 'students'])),
                      _row('Other Requirements',
                          _pick(tuition, ['other_requirements', 'requirements', 'tutor_requirement', 'tutor_requirements'])),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Contact info (usually only present after the guardian is
                  // revealed / eligible). Shown only when the API returns it.
                  _ContactCard(tuition: tuition),

                  // Anything else the API sent that we didn't render above —
                  // shown automatically so no field is ever missed.
                  _AdditionalInfoCard(tuition: tuition),

                  // Applicant count
                  if (tuition['total_applicants'] != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.goldSoft,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                            color: AppTheme.accentColor.withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.groups_outlined,
                              color: AppTheme.goldDeep, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            '${tuition['total_applicants']} teachers already applied',
                            style: const TextStyle(
                              color: AppTheme.goldDeep,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),

                  // Apply / Already Applied button.
                  // Show "Apply" by default. Only hide it if the teacher has
                  // already applied, or if the backend EXPLICITLY says the
                  // teacher is not eligible (can_apply == false). When the flag
                  // is absent we still allow applying — the server does the
                  // final eligibility check when the application is submitted.
                  if (tuition['has_applied'] == true)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withOpacity(0.10),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                            color: AppTheme.successColor.withOpacity(0.30)),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_rounded,
                                  color: AppTheme.successColor, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Already Applied',
                                style: TextStyle(
                                  color: AppTheme.successColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          // After applying, let the teacher copy this tuition
                          // code so they can paste/select it when adding a demo.
                          if (_pick(tuition, ['tuition_code']).isNotEmpty) ...[
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () =>
                                  _copyCode(_pick(tuition, ['tuition_code'])),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: AppTheme.successColor
                                          .withOpacity(0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _pick(tuition, ['tuition_code']),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.copy,
                                        size: 18,
                                        color: AppTheme.primaryColor),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Tap the code to copy — use it when adding a demo class',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  else if (tuition['can_apply'] == false)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 16, horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppTheme.mist,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Text(
                        _pick(tuition, [
                              'apply_reason',
                              'not_eligible_reason',
                              'eligibility_message',
                            ]).isNotEmpty
                            ? _pick(tuition, [
                                'apply_reason',
                                'not_eligible_reason',
                                'eligibility_message',
                              ])
                            : 'Not eligible to apply',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.slate,
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _showApplyDialog(tuition['id']),
                        icon: const Icon(Icons.send_rounded),
                        label: const Text('Apply for this Tuition'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          textStyle: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Returns the first non-empty value among [keys], or '' if none present.
  /// Lets us support several possible API field names for the same info.
  String _pick(Map<String, dynamic> data, List<String> keys) {
    for (final k in keys) {
      final v = data[k];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') continue;
      return s;
    }
    return '';
  }

  /// Prefix a currency symbol when the value is a bare number.
  String _money(String value) {
    if (value.isEmpty) return '';
    final hasSymbol = value.contains('৳') ||
        value.toLowerCase().contains('tk') ||
        value.contains('%');
    return hasSymbol ? value : '৳$value';
  }

  /// A detail row that hides itself when the value is empty.
  Widget _row(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return _DetailRow(label, value);
  }

  /// A tappable address row that opens the location in Google Maps.
  /// Uses the address itself plus area/city to build a precise search query.
  Widget _addressRow(String label, String address, String area, String city) {
    if (address.trim().isEmpty) return const SizedBox.shrink();

    final query = [address, area, city]
        .where((p) => p.trim().isNotEmpty)
        .toSet()
        .join(', ');

    return InkWell(
      onTap: () => _openMaps(query),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: 130,
              child: Text(
                'Address',
                style: TextStyle(
                  color: AppTheme.slate,
                  fontSize: 13,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    address,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Row(
                    children: [
                      Icon(Icons.map, size: 14, color: AppTheme.primaryColor),
                      SizedBox(width: 4),
                      Text(
                        'Open in Google Maps',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryColor,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Launches Google Maps with a search for the given location text.
  Future<void> _openMaps(String query) async {
    final encoded = Uri.encodeComponent(query);
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$encoded');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps')),
        );
      }
    }
  }

  /// Copies the tuition code to the clipboard so the teacher can reuse it
  /// when creating a demo class.
  Future<void> _copyCode(String code) async {
    if (code.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied "$code" to clipboard')),
    );
  }

  void _showApplyDialog(int tuitionId) {
    final referenceController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Apply for Tuition'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Please provide your authority reference (if any):',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: referenceController,
              decoration: const InputDecoration(
                labelText: 'Authority Reference',
                hintText: 'e.g., Referred by Mr. X',
              ),
              maxLines: 3,
              minLines: 1,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final provider =
                  Provider.of<TuitionProvider>(context, listen: false);
              final result = await provider.applyForTuition(
                tuitionId,
                referenceController.text.trim(),
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    result['message'] ??
                        (result['success'] == true
                            ? 'Applied successfully!'
                            : 'Failed to apply'),
                  ),
                  backgroundColor: result['success'] == true
                      ? AppTheme.successColor
                      : AppTheme.errorColor,
                ),
              );
              if (result['success'] == true) {
                provider.loadTuitionDetails(tuitionId);
              }
            },
            child: const Text('Submit Application'),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SectionCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    // Hide the whole card (title + divider) if every row rendered nothing.
    // Empty rows come back as SizedBox.shrink() (width/height == 0).
    final visible = children.where((w) => w is! SizedBox).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 15,
                decoration: BoxDecoration(
                  color: AppTheme.accentColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: AppTheme.gapSm),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.gapMd),
          const HairlineDivider(),
          const SizedBox(height: AppTheme.gapSm),
          ...visible,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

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
                color: AppTheme.slate,
                fontSize: 13,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows guardian/contact info with tap-to-call and WhatsApp buttons.
/// Only rendered when the API actually returns a contact number.
class _ContactCard extends StatelessWidget {
  final Map<String, dynamic> tuition;

  const _ContactCard({required this.tuition});

  String _pick(List<String> keys) {
    for (final k in keys) {
      final v = tuition[k];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') continue;
      return s;
    }
    return '';
  }

  Future<void> _launch(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final phone = _pick(
        ['contact', 'contact_number', 'phone', 'phone_number', 'mobile', 'whatsapp']);
    final instruction =
        _pick(['contact_instruction', 'apply_instruction', 'sms_instruction']);

    if (phone.isEmpty && instruction.isEmpty) {
      return const SizedBox.shrink();
    }

    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 15,
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: AppTheme.gapSm),
                const Text(
                  'Contact',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            const HairlineDivider(),
            const SizedBox(height: AppTheme.gapMd),
            if (instruction.isNotEmpty) ...[
              Text(
                instruction,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.slate,
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (phone.isNotEmpty) ...[
              Row(
                children: [
                  const Icon(Icons.phone_outlined,
                      size: 18, color: AppTheme.primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    phone,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _launch(Uri.parse('tel:$digits')),
                      icon: const Icon(Icons.call, size: 18),
                      label: const Text('Call'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _launch(Uri.parse(
                          'https://wa.me/${digits.replaceAll('+', '')}')),
                      icon: const Icon(Icons.chat, size: 18),
                      label: const Text('WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Automatically renders any remaining API fields we didn't explicitly place
/// in a section above. Guarantees no data from the backend is ever hidden.
class _AdditionalInfoCard extends StatelessWidget {
  final Map<String, dynamic> tuition;

  const _AdditionalInfoCard({required this.tuition});

  // Keys already shown elsewhere or that are internal/not useful to display.
  static const Set<String> _handled = {
    'id',
    'class', 'student_class',
    'subject', 'subjects', 'subject_name', 'prefered_subjects', 'preferred_subjects',
    'medium', 'version',
    'day_per_week', 'days_per_week', 'day', 'days',
    'time', 'preferred_time', 'prefered_time', 'tuition_time', 'tution_time', 'class_time',
    'duration', 'class_duration', 'prefered_duration', 'preferred_duration',
    'category', 'tuition_category',
    'curriculum', 'syllabus',
    'salary', 'salary_amount', 'salary_range', 'salary_from_to',
    'media_fee', 'media_commission', 'media', 'commission', 'media_charge',
    'city', 'district', 'area', 'location', 'address', 'full_address', 'tuition_address',
    'prefered_gender', 'preferred_gender', 'gender',
    'number_of_students', 'no_of_students', 'students',
    'other_requirements', 'requirements', 'tutor_requirement', 'tutor_requirements',
    'contact', 'contact_number', 'phone', 'phone_number', 'mobile', 'whatsapp',
    'contact_instruction', 'apply_instruction', 'sms_instruction',
    'tuition_code', 'start_date',
    // Guardian's private note about the student — must never be shown to teachers.
    'student_short_details', 'student_details', 'short_details',
    // Flags used by the UI logic, not for display.
    'has_applied', 'can_apply', 'total_applicants', 'status',
    'created_at', 'updated_at', 'deleted_at',
  };

  String _humanize(String key) {
    final cleaned = key.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    return cleaned
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    tuition.forEach((key, value) {
      if (_handled.contains(key)) return;
      if (value == null) return;
      // Skip nested objects/lists — only show simple scalar values.
      if (value is Map || value is List) return;
      final s = value.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return;
      rows.add(_DetailRow(_humanize(key), s));
    });

    if (rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _SectionCard(
        title: 'Additional Information',
        children: rows,
      ),
    );
  }
}
