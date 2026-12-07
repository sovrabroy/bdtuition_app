import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Staff assignment detail: which teacher, which tuition, the assignment
/// status — and the comment with the **Cancellation Pending badge next to
/// the comment too** (web task #1: the badge used to show only in the
/// status cell on the web panel, so staff missed it when reading the
/// comment).
class StaffAssignmentDetailScreen extends StatefulWidget {
  final int assignmentId;
  final String title;

  const StaffAssignmentDetailScreen({
    super.key,
    required this.assignmentId,
    required this.title,
  });

  @override
  State<StaffAssignmentDetailScreen> createState() =>
      _StaffAssignmentDetailScreenState();
}

class _StaffAssignmentDetailScreenState
    extends State<StaffAssignmentDetailScreen> {
  Map<String, dynamic>? _assignment;
  bool _loading = true;
  String? _error;
  bool _deciding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _decideCancellation(bool approve) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve
            ? 'Approve this cancellation?'
            : 'Reject this cancellation?'),
        content: Text(approve
            ? 'The assignment and the lead will both become Cancelled.'
            : 'The assignment stays active and the lead stays Booked.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deciding = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = approve
        ? await staff.approveCancellation(widget.assignmentId)
        : await staff.rejectCancellation(widget.assignmentId);
    if (!mounted) return;
    setState(() => _deciding = false);
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success
                ? 'Done'
                : 'Could not decide the cancellation')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (success) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getAssignmentDetail(widget.assignmentId);
    if (!mounted) return;
    if (res['success'] == true) {
      final a = res['assignment'] ?? res['data'];
      setState(() {
        _assignment = a is Map ? Map<String, dynamic>.from(a) : {};
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Could not load this assignment.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _assignment ?? {};
    final teacher = a['teacher'] is Map
        ? Map<String, dynamic>.from(a['teacher'] as Map)
        : null;
    final tuition = a['tuition'] is Map
        ? Map<String, dynamic>.from(a['tuition'] as Map)
        : null;
    final status = (a['status'] ?? '').toString();
    final comment = (a['comment'] ??
            a['comments'] ??
            a['remarks'] ??
            a['cancel_comment'] ??
            '')
        .toString();
    final cancelPending = (a['cancellation_pending'] == true) ||
        status.toLowerCase().contains('cancellation pending') ||
        status.toLowerCase().contains('cancel_pending') ||
        comment.toLowerCase().contains('cancellation pending');

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const SectionHeader(
                          eyebrow: 'Assignment', title: 'Assignment Details'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          children: [
                            _row(Icons.person_outline, 'Teacher',
                                teacher?['name'] ?? a['teacher_name']),
                            _row(Icons.school_outlined, 'Tuition',
                                tuition?['tuition_code'] ?? a['tuition_code']),
                            _row(Icons.menu_book_outlined, 'Subjects',
                                tuition?['prefered_subjects'] ??
                                    tuition?['subjects']),
                            _row(Icons.place_outlined, 'Area',
                                [tuition?['area'], tuition?['city']]
                                    .where((e) => e != null)
                                    .join(', ')),
                            _row(Icons.payments_outlined, 'Salary',
                                tuition?['salary'] != null
                                    ? '৳${tuition!['salary']}'
                                    : null),
                            _row(Icons.info_outline, 'Status',
                                status.isEmpty ? null : status),
                            _row(Icons.schedule_outlined, 'Assigned',
                                a['date'] ?? a['assigned_date']),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Comment', title: 'Staff Comment'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    comment.isEmpty
                                        ? 'No comment on this assignment.'
                                        : comment,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                                // Cancellation Pending badge NEXT TO the
                                // comment — not only in the status cell.
                                if (cancelPending) ...[
                                  const SizedBox(width: 8),
                                  const Pill('Cancellation Pending',
                                      tone: PillTone.warning),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (cancelPending) ...[
                        const SizedBox(height: AppTheme.gapMd),
                        Consumer<StaffProvider>(
                          builder: (context, staff, _) {
                            // Admin-only: agents and Call staff never see
                            // these buttons, and the backend returns 403
                            // for them too.
                            if (!staff.isAdmin) {
                              return const Text(
                                'This assignment has a cancellation pending. Only '
                                'an admin can approve the cancellation.',
                                style: TextStyle(
                                    color: AppTheme.slate, fontSize: 12),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'This assignment has a cancellation pending.',
                                  style: TextStyle(
                                      color: AppTheme.slate, fontSize: 12),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: LoadingButton(
                                        label: 'Approve Cancellation',
                                        loading: _deciding,
                                        onPressed: () =>
                                            _decideCancellation(true),
                                        icon: Icons.check_circle_outline,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _deciding
                                            ? null
                                            : () =>
                                                _decideCancellation(false),
                                        icon: const Icon(
                                            Icons.cancel_outlined,
                                            size: 18),
                                        label:
                                            const Text('Reject'),
                                        style: OutlinedButton.styleFrom(
                                            minimumSize:
                                                const Size(0, 48)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _row(IconData icon, String label, dynamic value) {
    final v = (value == null || value.toString().isEmpty)
        ? '—'
        : value.toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          SizedBox(
            width: 80,
            child: Text('$label:',
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slate,
                    fontSize: 13)),
          ),
          Expanded(
            child: Text(v,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
