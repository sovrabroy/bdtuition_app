import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_assignment_detail_screen.dart';

/// Cancellation requests LIST (M25): every assignment with a
/// cancellation actually pending (status / flag / comment — the same
/// rule as the Cancellation Pending badge).
///
/// Read-only for staff: approve/reject are admin-only. The buttons
/// are shown only when the logged-in source is manage_admin
/// (StaffProvider.isAdmin), and the backend returns 403 for anyone
/// else — the same gating as the detail screen's decision buttons.
/// Non-admins see an honest note instead of dead buttons.
class StaffAssignmentCancellationsScreen extends StatefulWidget {
  const StaffAssignmentCancellationsScreen({super.key});

  @override
  State<StaffAssignmentCancellationsScreen> createState() =>
      _StaffAssignmentCancellationsScreenState();
}

class _StaffAssignmentCancellationsScreenState
    extends State<StaffAssignmentCancellationsScreen> {
  bool _decidingId = false;
  int? _decidingFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false)
          .loadAssignmentCancellations();
    });
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false)
        .loadAssignmentCancellations();
  }

  Future<void> _decide(int assignmentId, bool approve) async {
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
    setState(() {
      _decidingId = true;
      _decidingFor = assignmentId;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = approve
        ? await staff.approveCancellation(assignmentId)
        : await staff.rejectCancellation(assignmentId);
    if (!mounted) return;
    setState(() {
      _decidingId = false;
      _decidingFor = null;
    });
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success ? 'Done' : 'Could not decide the cancellation')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cancellation Requests')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: _reload,
            child: staff.assignmentCancellationsLoading
                ? const Center(child: CircularProgressIndicator())
                : staff.assignmentCancellations.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 48),
                          staff.error != null
                              ? ErrorStateView(
                                  message: staff.error!, onRetry: _reload)
                              : const EmptyState(
                                  icon: Icons.cancel_schedule_send_outlined,
                                  title: 'No cancellation requests',
                                  message:
                                      'No assignment has a cancellation pending right now.',
                                ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: staff.assignmentCancellations.length,
                        itemBuilder: (context, i) => _card(
                            staff, staff.assignmentCancellations[i]),
                      ),
          );
        },
      ),
    );
  }

  Widget _card(StaffProvider staff, dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final teacher = m['teacher'] is Map
        ? Map<String, dynamic>.from(m['teacher'] as Map)
        : null;
    final tuition = m['tuition'] is Map
        ? Map<String, dynamic>.from(m['tuition'] as Map)
        : null;
    final teacherName =
        (teacher?['name'] ?? m['teacher_name'] ?? 'Teacher').toString();
    final code = (tuition?['tuition_code'] ??
            m['tuition_code'] ??
            m['code'] ??
            '')
        .toString();
    final id = m['id'];
    final assignmentId = id is int ? id : int.tryParse('$id') ?? 0;
    final comment = (m['comment'] ?? '').toString();
    final deciding = _decidingId && _decidingFor == assignmentId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        onTap: assignmentId == 0
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffAssignmentDetailScreen(
                      assignmentId: assignmentId,
                      title: code.isEmpty ? teacherName : code,
                    ),
                  ),
                ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    code.isEmpty ? teacherName : code,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                const Pill('Cancellation Pending', tone: PillTone.warning),
              ],
            ),
            const SizedBox(height: 6),
            _row(Icons.person_outline, 'Teacher: $teacherName'),
            if (tuition != null && tuition['subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${tuition['subjects']}'),
            if (comment.isNotEmpty)
              _row(Icons.comment_outlined, comment),
            const SizedBox(height: 10),
            if (staff.isAdmin)
              Row(
                children: [
                  Expanded(
                    child: LoadingButton(
                      label: 'Approve',
                      loading: deciding,
                      onPressed: deciding
                          ? null
                          : () => _decide(assignmentId, true),
                      icon: Icons.check_circle_outline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          deciding ? null : () => _decide(assignmentId, false),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48)),
                    ),
                  ),
                ],
              )
            else
              const Text(
                'Only a Manage admin can approve or reject this cancellation.',
                style: TextStyle(color: AppTheme.slate, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppTheme.sage),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
