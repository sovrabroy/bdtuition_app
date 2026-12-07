import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_assignment_detail_screen.dart';

/// Staff assignments list: which teacher is assigned to which tuition,
/// from the live staff API. Read-only here — assignments are made from the
/// office/call panel, not from this app.
class StaffAssignmentsScreen extends StatefulWidget {
  const StaffAssignmentsScreen({super.key});

  @override
  State<StaffAssignmentsScreen> createState() => _StaffAssignmentsScreenState();
}

class _StaffAssignmentsScreenState extends State<StaffAssignmentsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadAssignments();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        return RefreshIndicator(
          onRefresh: staff.loadAssignments,
          child: staff.assignmentsLoading
              ? const Center(child: CircularProgressIndicator())
              : staff.assignments.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 48),
                        staff.error != null
                            ? ErrorStateView(
                                message: staff.error!,
                                onRetry: staff.loadAssignments)
                            : EmptyState(
                                icon: Icons.assignment_turned_in_outlined,
                                title: 'No assignments yet',
                                message:
                                    'Assignments will appear here once teachers are matched to tuitions.',
                                action: OutlinedButton.icon(
                                  onPressed: staff.loadAssignments,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Refresh'),
                                ),
                              ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: staff.assignments.length,
                      itemBuilder: (context, i) =>
                          _card(staff.assignments[i]),
                    ),
        );
      },
    );
  }

  Widget _card(dynamic item) {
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
    final status = (m['status'] ?? '').toString();
    final id = m['id'];
    final cancelPending = status.toLowerCase().contains('cancellation pending') ||
        status.toLowerCase().contains('cancel_pending') ||
        (m['cancellation_pending'] == true);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        onTap: id == null
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffAssignmentDetailScreen(
                      assignmentId:
                          id is int ? id : int.tryParse('$id') ?? 0,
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
                if (status.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.sageSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(status,
                        style: const TextStyle(
                            color: AppTheme.forest,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
            // Cancellation Pending badge next to the comment too — the
            // web panel used to show it only in the status cell.
            if (cancelPending) ...[
              const SizedBox(height: 6),
              const Pill('Cancellation Pending', tone: PillTone.warning),
            ],
            const SizedBox(height: 6),
            _row(Icons.person_outline, 'Teacher: $teacherName'),
            if (tuition != null && tuition['subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${tuition['subjects']}'),
            if (tuition != null && (tuition['area'] != null))
              _row(Icons.place_outlined,
                  [tuition['area'], tuition['city']]
                      .where((e) => e != null)
                      .join(', ')),
            if (m['date'] != null || m['assigned_date'] != null)
              _row(Icons.schedule_outlined,
                  'Assigned: ${(m['date'] ?? m['assigned_date']).toString().substring(0, 10)}'),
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
