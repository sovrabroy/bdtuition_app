import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';

/// My Demos & Visits — the demo classes scheduled for this guardian's own
/// tuitions, with the OTP status for each demo and the teacher check-in
/// history (visit proof) for that demo.
///
/// Data comes from GET /guardian/demos, which is scoped server-side to the
/// guardian's own tuitions (phone -> tuitions.gurdian_number). The OTP
/// code itself is never sent — only its status — and check-ins expose only
/// the visit time, server-verified distance and the genuine/unverified
/// verdict, never another guardian's data or raw coordinates.
class GuardianDemosScreen extends StatefulWidget {
  const GuardianDemosScreen({super.key});

  @override
  State<GuardianDemosScreen> createState() => _GuardianDemosScreenState();
}

class _GuardianDemosScreenState extends State<GuardianDemosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GuardianProvider>(context, listen: false).loadMyDemos();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GuardianProvider>(
      builder: (context, guardian, _) {
        return RefreshIndicator(
          onRefresh: guardian.loadMyDemos,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader(
                eyebrow: 'Demo Classes',
                title: 'My Demos & Visits',
              ),
              const SizedBox(height: 6),
              const Text(
                'Demo schedules for your tuitions, with visit proof from teacher check-ins.',
                style: TextStyle(color: AppTheme.slate, fontSize: 13),
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.demosLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (guardian.demos.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: EmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No demo scheduled yet',
                    message: guardian.error ??
                        'When a demo class is scheduled for your tuition, it will appear here with its visit details.',
                    action: OutlinedButton.icon(
                      onPressed: guardian.loadMyDemos,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ),
                )
              else
                ...guardian.demos.map(_demoCard),
              if (guardian.error != null && guardian.demos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ErrorStateView(
                      message: guardian.error!,
                      onRetry: guardian.loadMyDemos),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _demoCard(dynamic item) {
    final checkIns = (item['check_ins'] as List?) ?? [];
    final genuine = item['genuine_visits'] ?? 0;
    final scheduled = _formatDateTime(item['scheduled_at']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.sageSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.school_outlined,
                      color: AppTheme.forest, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['teacher_name']?.toString() ?? 'Demo class',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (scheduled != null) ...[
                        const SizedBox(height: 2),
                        Text(scheduled,
                            style: const TextStyle(
                                color: AppTheme.slate, fontSize: 13)),
                      ],
                    ],
                  ),
                ),
                if (item['status'] != null)
                  _statusChip(item['status'].toString()),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            const HairlineDivider(),
            const SizedBox(height: AppTheme.gapSm),
            if (item['tuition_code'] != null)
              _row(Icons.confirmation_number_outlined, 'Tuition',
                  item['tuition_code'].toString()),
            if (item['otp_status'] != null)
              _row(Icons.sms_outlined, 'OTP',
                  _otpLabel(item['otp_status'].toString())),
            if (item['notes'] != null &&
                item['notes'].toString().isNotEmpty)
              _row(Icons.note_outlined, 'Note', item['notes'].toString()),
            _row(Icons.how_to_reg_outlined, 'Visits verified',
                '$genuine of ${checkIns.length} check-in(s)'),
            const SizedBox(height: AppTheme.gapMd),
            const Text(
              'CHECK-IN HISTORY',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppTheme.slate,
              ),
            ),
            const SizedBox(height: 8),
            if (checkIns.isEmpty)
              const Text(
                'No check-in recorded for this demo yet.',
                style: TextStyle(color: AppTheme.slate, fontSize: 13),
              )
            else
              ...checkIns.map(_checkInRow),
          ],
        ),
      ),
    );
  }

  Widget _checkInRow(dynamic ci) {
    final genuine = ci['is_genuine'] == true;
    final when = _formatDateTime(ci['checked_in_at']);
    final distance = ci['distance_m'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            genuine ? Icons.verified_outlined : Icons.help_outline,
            size: 18,
            color: genuine ? AppTheme.successColor : AppTheme.warningColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  when ?? 'Check-in',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                ),
                if (ci['verification'] != null)
                  Text(ci['verification'].toString(),
                      style: const TextStyle(
                          color: AppTheme.slate, fontSize: 13)),
                if (distance != null)
                  Text('Distance from your location: ${_formatDistance(distance)}',
                      style: const TextStyle(
                          color: AppTheme.slate, fontSize: 13)),
              ],
            ),
          ),
          _genuineChip(genuine),
        ],
      ),
    );
  }

  Widget _genuineChip(bool genuine) {
    final c = genuine ? AppTheme.successColor : AppTheme.warningColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        genuine ? 'Verified visit' : 'Unverified',
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color c = AppTheme.textSecondary;
    if (s.contains('complete') || s.contains('done') || s.contains('verified')) {
      c = AppTheme.successColor;
    }
    if (s.contains('schedul') || s.contains('pending')) {
      c = AppTheme.warningColor;
    }
    if (s.contains('cancel')) c = AppTheme.errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          Text('$label:  ',
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.slate,
                  fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.ink,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _otpLabel(String raw) {
    final s = raw.toLowerCase();
    if (s.contains('verif')) return 'Verified by SMS OTP';
    if (s.contains('sent') || s.contains('pending')) return 'OTP sent — awaiting verification';
    if (s.contains('fail') || s.contains('expir')) return 'OTP $raw';
    return raw;
  }

  String? _formatDateTime(dynamic raw) {
    if (raw == null || raw.toString().isEmpty) return null;
    final dt = DateTime.tryParse(raw.toString());
    if (dt == null) return raw.toString();
    return DateFormat('EEE, dd MMM yyyy • hh:mm a').format(dt.toLocal());
  }

  String _formatDistance(dynamic raw) {
    final d = raw is num ? raw.toDouble() : double.tryParse('$raw');
    if (d == null) return '$raw m';
    if (d >= 1000) return '${(d / 1000).toStringAsFixed(2)} km';
    return '${d.toStringAsFixed(0)} m';
  }
}
