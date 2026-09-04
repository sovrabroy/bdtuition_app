import 'package:flutter/material.dart';
import 'apply_confirmation_screen.dart';
import '../auth/login_screen.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../widgets/premium.dart';

/// Accent palette + avatar glyph derived from the tuition's preferred tutor
/// gender. Female → rose, Male → blue, unknown → brand forest. Drives the
/// entire Tuition Details page so the colour reflects who's wanted.
class _DetailTheme {
  final Color primary;
  final Color soft;
  final Color footer;
  final IconData avatar;
  final IconData genderIcon;
  final String label;

  const _DetailTheme(
    this.primary,
    this.soft,
    this.footer,
    this.avatar,
    this.genderIcon,
    this.label,
  );

  static const _DetailTheme neutral = _DetailTheme(
    AppTheme.forest,
    AppTheme.sageSoft,
    Color(0xFFF1F6F2),
    Icons.person_rounded,
    Icons.people_alt_rounded,
    'Tutor Wanted',
  );

  static _DetailTheme of(String raw) {
    final g = raw.trim().toLowerCase();
    if (g.contains('female') || g == 'f') {
      return const _DetailTheme(
        Color(0xFFD81B60),
        Color(0xFFFCE4EC),
        Color(0xFFFDF1F6),
        Icons.face_3_rounded,
        Icons.female_rounded,
        'Female Tutor Wanted',
      );
    }
    if (g.contains('male') || g == 'm') {
      return const _DetailTheme(
        Color(0xFF1565C0),
        Color(0xFFE3F2FD),
        Color(0xFFEFF6FE),
        Icons.face_rounded,
        Icons.male_rounded,
        'Male Tutor Wanted',
      );
    }
    return neutral;
  }
}

class TuitionDetailScreen extends StatefulWidget {
  final int tuitionId;

  const TuitionDetailScreen({super.key, required this.tuitionId});

  @override
  State<TuitionDetailScreen> createState() => _TuitionDetailScreenState();
}

class _TuitionDetailScreenState extends State<TuitionDetailScreen> {
  _DetailTheme _gt = _DetailTheme.neutral;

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
        actions: [
          Consumer<FavoritesProvider>(
            builder: (context, favs, _) {
              final isFav = favs.isFavorite(widget.tuitionId);
              return IconButton(
                tooltip: isFav ? 'Remove from favorites' : 'Save to favorites',
                icon: Icon(isFav
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded),
                onPressed: () async {
                  final nowFav = await favs.toggle(widget.tuitionId);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(milliseconds: 900),
                        content: Text(nowFav
                            ? 'Saved to favorites'
                            : 'Removed from favorites'),
                      ),
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: Consumer<TuitionProvider>(
        builder: (context, provider, _) {
          final tuition = provider.selectedTuition;
          if (tuition == null) return const SizedBox.shrink();
          return _buildApplyBar(context, provider, tuition);
        },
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

          _gt = _DetailTheme.of(_pick(
              tuition, ['prefered_gender', 'preferred_gender', 'gender']));

          return RefreshIndicator(
            onRefresh: () => provider.loadTuitionDetails(widget.tuitionId),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(tuition),
                  const SizedBox(height: 16),

                  // Details sections. Each row uses _pick() so it works no
                  // matter which key name the API sends, and empty values are
                  // hidden instead of showing "N/A".
                  _SectionCard(
                    title: 'Tuition Information',
                    icon: Icons.school_rounded,
                    accent: _gt.primary,
                    children: [
                      _row('Class', _pick(tuition, ['class', 'student_class']),
                          icon: Icons.class_outlined),
                      _row(
                          'Subject',
                          _pick(tuition, ['subject', 'subjects', 'subject_name', 'prefered_subjects', 'preferred_subjects']),
                          icon: Icons.menu_book_rounded),
                      _row('Medium', _pick(tuition, ['medium', 'version']),
                          icon: Icons.language_rounded),
                      _row(
                          'Days Per Week',
                          _pick(tuition,
                              ['day_per_week', 'days_per_week', 'day', 'days']),
                          icon: Icons.calendar_today_rounded),
                      _row(
                          'Time',
                          _pick(tuition, [
                            'time',
                            'preferred_time',
                            'prefered_time',
                            'tuition_time',
                            'tution_time',
                            'class_time'
                          ]),
                          icon: Icons.access_time_rounded),
                      _row(
                          'Duration',
                          _pick(tuition, ['duration', 'class_duration', 'prefered_duration', 'preferred_duration']),
                          icon: Icons.hourglass_bottom_rounded),
                      _row('Category',
                          _pick(tuition, ['category', 'tuition_category']),
                          icon: Icons.category_rounded),
                      _row('Curriculum',
                          _pick(tuition, ['curriculum', 'syllabus']),
                          icon: Icons.auto_stories_rounded),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Salary & Fees',
                    icon: Icons.payments_rounded,
                    accent: _gt.primary,
                    children: [
                      _row('Salary',
                          _money(_pick(tuition, ['salary', 'salary_amount'])),
                          icon: Icons.account_balance_wallet_rounded),
                      _row(
                          'Salary Range',
                          _pick(tuition, ['salary_range', 'salary_from_to']),
                          icon: Icons.trending_up_rounded),
                      _row(
                          'Media Fee',
                          _pick(tuition, [
                            'media_fee',
                            'media_commission',
                            'media',
                            'commission',
                            'media_charge'
                          ]),
                          icon: Icons.receipt_long_rounded),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Location',
                    icon: Icons.location_on_rounded,
                    accent: _gt.primary,
                    children: [
                      _row('City', _pick(tuition, ['city', 'district']),
                          icon: Icons.location_city_rounded),
                      _row('Area', _pick(tuition, ['area', 'location']),
                          icon: Icons.map_rounded),
                      _addressRow(
                        'Address',
                        _pick(tuition,
                            ['address', 'full_address', 'tuition_address']),
                        _pick(tuition, ['area', 'location']),
                        _pick(tuition, ['city', 'district']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _SectionCard(
                    title: 'Tutor Preference',
                    icon: Icons.person_search_rounded,
                    accent: _gt.primary,
                    children: [
                      _row(
                          'Preferred Gender',
                          _pick(tuition,
                              ['prefered_gender', 'preferred_gender', 'gender']),
                          icon: _gt.genderIcon),
                      _row(
                          'Preferred University',
                          _pick(tuition, [
                            'prefered_university',
                            'preferred_university',
                            'university'
                          ]),
                          icon: Icons.account_balance_rounded),
                      _row(
                          'Number of Students',
                          _pick(tuition, [
                            'number_of_students',
                            'no_of_students',
                            'students'
                          ]),
                          icon: Icons.groups_rounded),
                      _row(
                          'Other Requirements',
                          _pick(tuition, ['other_requirements', 'requirements', 'tutor_requirement', 'tutor_requirements']),
                          icon: Icons.checklist_rounded),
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
                  const SizedBox(height: 16),

                  // Once applied, let the teacher copy this tuition code so they
                  // can reuse it when adding a demo class. The primary Apply /
                  // Already-Applied CTA lives in the sticky bottom bar.
                  if (tuition['has_applied'] == true &&
                      _pick(tuition, ['tuition_code']).isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withOpacity(0.08),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(
                            color: AppTheme.successColor.withOpacity(0.25)),
                      ),
                      child: Column(
                        children: [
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
                                      size: 18, color: AppTheme.primaryColor),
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
                      ),
                    ),
                  const SizedBox(height: 12),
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

  /// Gender-tinted hero header: code, location, salary, a "Female/Male Tutor
  /// Wanted" pill, an avatar, the quick chips, and the time strip.
  Widget _header(Map<String, dynamic> tuition) {
    final code = _pick(tuition, ['tuition_code']);
    final location = [
      _pick(tuition, ['area', 'location']),
      _pick(tuition, ['city', 'district']),
    ].where((s) => s.isNotEmpty).join(', ');
    final salary = _pick(tuition, ['salary', 'salary_amount']);
    return FadeIn(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _gt.soft,
          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
          border: Border.all(color: _gt.primary.withOpacity(0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _headerInfo(code, location, salary)),
                const SizedBox(width: 12),
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: _gt.primary.withOpacity(0.25)),
                  ),
                  child: Icon(_gt.avatar, color: _gt.primary, size: 34),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _headerChips(tuition),
            const SizedBox(height: 12),
            _timeStrip(tuition),
          ],
        ),
      ),
    );
  }

  Widget _headerInfo(String code, String location, String salary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'TUITION CODE',
              style: TextStyle(
                color: _gt.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(width: 6),
            if (code.isNotEmpty)
              InkWell(
                onTap: () => _copyCode(code),
                child: Icon(Icons.copy_rounded, size: 14, color: _gt.primary),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (code.isNotEmpty)
          Text(
            code,
            style: const TextStyle(
              color: AppTheme.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        if (location.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 15, color: AppTheme.slate),
              const SizedBox(width: 3),
              Expanded(
                child: Text(location,
                    style:
                        const TextStyle(color: AppTheme.slate, fontSize: 13)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '৳${salary.isEmpty ? '0' : salary}',
              style: TextStyle(
                color: _gt.primary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 4),
            const Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Text('/ month',
                  style: TextStyle(color: AppTheme.muted, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _gt.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_gt.genderIcon, size: 14, color: _gt.primary),
              const SizedBox(width: 5),
              Text(
                _gt.label,
                style: TextStyle(
                  color: _gt.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerChips(Map<String, dynamic> tuition) {
    final klass = _pick(tuition, ['class', 'student_class']);
    final medium = _pick(tuition, ['medium', 'version']);
    final gender =
        _pick(tuition, ['prefered_gender', 'preferred_gender', 'gender']);
    final rawDays = _pick(tuition, ['day_per_week', 'days_per_week', 'day', 'days']);
    final days = rawDays.isEmpty
        ? ''
        : (RegExp(r'day', caseSensitive: false).hasMatch(rawDays)
            ? rawDays
            : '$rawDays Days/Week');
    final chips = <Widget>[];
    void add(IconData i, String t) {
      if (t.trim().isNotEmpty) {
        chips.add(_HeaderChip(icon: i, text: t, accent: _gt.primary));
      }
    }

    add(Icons.menu_book_rounded, klass);
    add(Icons.language_rounded, medium);
    add(_gt.genderIcon, gender);
    add(Icons.calendar_today_rounded, days);
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: chips);
  }

  Widget _timeStrip(Map<String, dynamic> tuition) {
    final time = _pick(tuition, [
      'time',
      'preferred_time',
      'prefered_time',
      'tuition_time',
      'tution_time',
      'class_time'
    ]);
    final duration = _pick(tuition,
        ['duration', 'class_duration', 'prefered_duration', 'preferred_duration']);
    final days =
        _pick(tuition, ['day_per_week', 'days_per_week', 'day', 'days']);
    if (time.isEmpty && duration.isEmpty && days.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.75),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        children: [
          _stripCell(Icons.access_time_rounded, 'Time to Teach', time),
          _stripDivider(),
          _stripCell(Icons.hourglass_bottom_rounded, 'Duration', duration),
          _stripDivider(),
          _stripCell(Icons.calendar_today_rounded, 'Days Per Week', days),
        ],
      ),
    );
  }

  Widget _stripDivider() => Container(
        width: 1,
        height: 30,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: _gt.primary.withOpacity(0.14),
      );

  Widget _stripCell(IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 16, color: _gt.primary),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: _gt.primary, fontSize: 10, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 1),
          Text(
            value.isEmpty ? '—' : value,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: AppTheme.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.15),
          ),
        ],
      ),
    );
  }

  /// Sticky bottom bar: salary + gender-tinted "Apply Now", or the applied /
  /// not-eligible states.
  Widget _buildApplyBar(BuildContext context, TuitionProvider provider,
      Map<String, dynamic> tuition) {
    final salary = _pick(tuition, ['salary', 'salary_amount']);
    final applied = tuition['has_applied'] == true;
    final blocked = tuition['can_apply'] == false;

    Widget child;
    if (applied) {
      child = Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.successColor.withOpacity(0.10),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: AppTheme.successColor.withOpacity(0.30)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded,
                color: AppTheme.successColor, size: 20),
            SizedBox(width: 8),
            Text('Already Applied',
                style: TextStyle(
                    color: AppTheme.successColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 16)),
          ],
        ),
      );
    } else if (blocked) {
      final reason = _pick(tuition,
          ['apply_reason', 'not_eligible_reason', 'eligibility_message']);
      child = Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: AppTheme.mist,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: AppTheme.line),
        ),
        child: Text(
          reason.isNotEmpty ? reason : 'Not eligible to apply',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: AppTheme.slate,
              fontWeight: FontWeight.w500,
              fontSize: 14),
        ),
      );
    } else {
      child = Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '৳${salary.isEmpty ? '0' : salary}',
                style: TextStyle(
                    color: _gt.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800),
              ),
              const Text('Salary',
                  style: TextStyle(color: AppTheme.muted, fontSize: 11)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        ApplyConfirmationScreen(tuitionId: tuition['id'])),
              ).then((appliedNow) {
                if (appliedNow == true) {
                  provider.loadTuitionDetails(tuition['id']);
                }
              }),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text('Apply Now'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _gt.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppTheme.line)),
          boxShadow: AppTheme.softShadow,
        ),
        child: child,
      ),
    );
  }

  /// A detail row that hides itself when the value is empty.
  Widget _row(String label, String value, {IconData? icon}) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return _DetailRow(label, value, icon: icon, accent: _gt.primary);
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
            Icon(Icons.location_on_rounded, size: 16, color: _gt.primary),
            const SizedBox(width: 8),
            const SizedBox(
              width: 96,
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
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: _gt.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.map, size: 14, color: _gt.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Open in Google Maps',
                        style: TextStyle(
                          fontSize: 12,
                          color: _gt.primary,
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

  // ignore: unused_element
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
                  final rawMessage = result['message']?.toString() ?? '';
                  final isUnauthenticated =
                      rawMessage.toLowerCase().contains('unauthenticated');
                  if (isUnauthenticated) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Your session has expired. Please log in again.'),
                        backgroundColor: AppTheme.errorColor,
                      ),
                    );
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        rawMessage.isNotEmpty
                            ? rawMessage
                            : (result['success'] == true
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
  final IconData? icon;
  final Color accent;

  const _SectionCard({
    required this.title,
    required this.children,
    this.icon,
    this.accent = AppTheme.accentColor,
  });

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
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: AppTheme.gapSm),
              if (icon != null) ...[
                Icon(icon, size: 17, color: accent),
                const SizedBox(width: 6),
              ],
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
  final IconData? icon;
  final Color accent;

  const _DetailRow(this.label, this.value,
      {this.icon, this.accent = AppTheme.forest});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: icon != null ? 96 : 130,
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

/// Small outlined chip used in the details hero header (gender-tinted).
class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color accent;

  const _HeaderChip({
    required this.icon,
    required this.text,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: accent.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
                fontSize: 12, color: accent, fontWeight: FontWeight.w600),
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

  /// Hard security blocklist. This card is deliberately fail-open for display
  /// (it renders any key the API sends so a new field is never missed), which
  /// makes it the one place a future backend change could accidentally leak the
  /// guardian's phone number to teachers. Contact routing is masked-call only,
  /// so ANY key that looks like a personal identifier is dropped here even if
  /// the API starts sending it. Over-blocking is the intended trade-off.
  static final RegExp _blocked = RegExp(
    r'gurdian|guardian|phone|mobile|contact|whats|number|serial|email|nid|password|token',
    caseSensitive: false,
  );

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
      if (_blocked.hasMatch(key)) return;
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
