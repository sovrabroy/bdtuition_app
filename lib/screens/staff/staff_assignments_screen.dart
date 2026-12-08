import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_assignment_detail_screen.dart';
import 'staff_assignment_create_screen.dart';
import 'staff_assignment_cancellations_screen.dart';

/// Staff assignments list: which teacher is assigned to which tuition,
/// from the live staff API. Read-only here — assignments are made from the
/// office/call panel, not from this app.
class StaffAssignmentsScreen extends StatefulWidget {
  const StaffAssignmentsScreen({super.key});

  @override
  State<StaffAssignmentsScreen> createState() => _StaffAssignmentsScreenState();
}

class _StaffAssignmentsScreenState extends State<StaffAssignmentsScreen> {
  String _view = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false)
          .loadAssignments(view: 'all');
    });
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false)
        .loadAssignments(view: _view);
  }

  void _setView(String view) {
    setState(() => _view = view);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        final canCreate = staff.hasPermission('app.assignment_create');
        final canCancelReq =
            staff.hasPermission('app.cancellation_requests');
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _viewChip('all', 'All'),
                    const SizedBox(width: 6),
                    _viewChip('mine', 'Mine'),
                    const SizedBox(width: 6),
                    _viewChip('complete', 'Complete'),
                    const SizedBox(width: 6),
                    _viewChip('cancelled', 'Canceled'),
                    const SizedBox(width: 6),
                    _viewChip('reports', 'Reports'),
                  ],
                ),
              ),
            ),
            if (canCreate || canCancelReq)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    if (canCreate)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const StaffAssignmentCreateScreen(),
                          ),
                        );
                        _reload();
                      },
                      icon: const Icon(Icons.add_outlined, size: 18),
                      label: const Text('New Assignment'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40)),
                    ),
                  ),
                  if (canCreate && canCancelReq)
                    const SizedBox(width: 10),
                  if (canCancelReq)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const StaffAssignmentCancellationsScreen(),
                          ),
                        ),
                      icon:
                          const Icon(Icons.cancel_schedule_send_outlined,
                              size: 18),
                      label: const Text('Cancel Requests'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: staff.assignmentsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _view == 'reports'
                        ? _reportsView(staff)
                        : staff.assignments.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 48),
                                  staff.error != null
                                      ? ErrorStateView(
                                          message: staff.error!,
                                          onRetry: _reload)
                                      : EmptyState(
                                          icon: Icons
                                              .assignment_turned_in_outlined,
                                          title: 'No assignments yet',
                                          message:
                                              'Assignments will appear here once teachers are matched to tuitions.',
                                          action: OutlinedButton.icon(
                                            onPressed: _reload,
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
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _viewChip(String value, String label) {
    final selected = _view == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.sageSoft,
      onSelected: (_) => _setView(value),
    );
  }

  /// Reports view: by-status counts + by-month totals from
  /// GET /staff/assignments?view=reports.
  Widget _reportsView(StaffProvider staff) {
    final report = staff.assignmentReport;
    final byStatus = report['by_status'] is Map
        ? Map<String, dynamic>.from(report['by_status'] as Map)
        : <String, dynamic>{};
    final byMonth = (report['by_month'] as List?) ?? [];
    final total = report['total'];
    if (staff.error != null) {
      return ListView(
        children: [
          const SizedBox(height: 48),
          ErrorStateView(message: staff.error!, onRetry: _reload),
        ],
      );
    }
    if (report.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 48),
          EmptyState(
            icon: Icons.bar_chart_outlined,
            title: 'Kono report nei',
            message:
                'Kono report nei. Assignment hole ekhane status ar month hishebe total dekhabe.',
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionHeader(
            eyebrow: 'Reports',
            title: 'Assignment Reports',
            subtitle: 'Status ar month hishebe assignment totals.'),
        const SizedBox(height: AppTheme.gapMd),
        PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total Assignments',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 4),
              Text('${total ?? 0}',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.gapXl),
        const Text('By Status',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (byStatus.isEmpty)
          const Text('Kono status data nei.',
              style: TextStyle(color: AppTheme.slate, fontSize: 13))
        else
          ...byStatus.entries.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PremiumCard(
                  child: Row(
                    children: [
                      Expanded(
                          child: Text('${e.key}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600))),
                      Text('${e.value}',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              )),
        const SizedBox(height: AppTheme.gapXl),
        const Text('By Month',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (byMonth.isEmpty)
          const Text('Kono monthly data nei.',
              style: TextStyle(color: AppTheme.slate, fontSize: 13))
        else
          ...byMonth.map((row) {
            final m = row as Map<String, dynamic>? ?? {};
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PremiumCard(
                child: Row(
                  children: [
                    Expanded(
                        child: Text('${m['month'] ?? ''}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600))),
                    Text('${m['total'] ?? 0}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            );
          }),
      ],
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
