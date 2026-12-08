import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Guardian tutor requests: guardians who applied for a tutor and are
/// waiting for staff to act. Approve (pending -> processing), reject
/// (pending -> rejected) or assign a teacher — assigning copies the
/// request into a real tuition and creates the assignment (lead
/// becomes Booked automatically).
class StaffGuardianRequestsScreen extends StatefulWidget {
  const StaffGuardianRequestsScreen({super.key});

  @override
  State<StaffGuardianRequestsScreen> createState() =>
      _StaffGuardianRequestsScreenState();
}

class _StaffGuardianRequestsScreenState
    extends State<StaffGuardianRequestsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadGuardianRequests();
      staff.loadTeachers();
    });
  }

  Future<void> _act(
      Future<Map<String, dynamic>> Function() call, String fallback) async {
    final res = await call();
    if (!mounted) return;
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            res['message']?.toString() ?? (ok ? 'Done' : fallback)),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _assignTeacher(int requestId) async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    int? selectedId;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign a teacher'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'A tuition will be created from this request and the '
                'teacher assigned — the lead becomes Booked automatically.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              decoration:
                  const InputDecoration(labelText: 'Pick a teacher'),
              items: staff.teachers.map((t) {
                final m = t as Map<String, dynamic>? ?? {};
                final id = m['id'];
                final name = (m['name'] ??
                        m['full_name'] ??
                        m['teacher_name'] ??
                        'Teacher')
                    .toString();
                return DropdownMenuItem<int>(
                  value: id is int ? id : int.tryParse('$id') ?? 0,
                  child: Text(name),
                );
              }).toList(),
              onChanged: (v) => selectedId = v,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, selectedId),
              child: const Text('Assign')),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _act(
      () => staff.assignTeacherToRequest(
          requestId: requestId, teacherId: picked),
      'Could not assign the teacher',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Guardian Requests')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: staff.loadGuardianRequests,
            child: staff.guardianRequestsLoading
                ? const Center(child: CircularProgressIndicator())
                : staff.guardianRequests.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 48),
                          staff.error != null
                              ? ErrorStateView(
                                  message: staff.error!,
                                  onRetry: staff.loadGuardianRequests)
                              : EmptyState(
                                  icon: Icons.family_restroom_outlined,
                                  title: 'No guardian requests',
                                  message:
                                      'Guardians who apply for a tutor will appear here.',
                                  action: OutlinedButton.icon(
                                    onPressed: staff.loadGuardianRequests,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Refresh'),
                                  ),
                                ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: staff.guardianRequests.length,
                        itemBuilder: (context, i) =>
                            _card(staff.guardianRequests[i]),
                      ),
          );
        },
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final canAct = Provider.of<StaffProvider>(context, listen: false)
        .hasPermission('app.guardian_requests');
    final name = (m['guardian_name'] ?? m['name'] ?? 'Guardian').toString();
    final status = (m['status'] ?? '').toString();
    final date = (m['created_at'] ?? '').toString();
    final id = m['id'];
    final requestId = id is int ? id : int.tryParse('$id') ?? 0;
    final s = status.toLowerCase();
    final requestPhone = (m['phone'] ??
            m['guardian_phone'] ??
            m['gurdian_number'] ??
            m['guardian_number'] ??
            '')
        .toString();
    final isPending = s == 'pending';
    final canAssign = s == 'pending' || s == 'processing';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                if (status.isNotEmpty)
                  Pill(status,
                      tone: status.toLowerCase().contains('pending')
                          ? PillTone.warning
                          : PillTone.sage),
              ],
            ),
            const SizedBox(height: 6),
            if (requestPhone.isNotEmpty)
              _row(Icons.phone_outlined, maskPhone(requestPhone)),
            if (m['subjects'] != null || m['preferred_subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${m['subjects'] ?? m['preferred_subjects']}'),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['student_class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['student_class']}'),
            if (m['preferred_tutor_gender'] != null)
              _row(Icons.person_outline,
                  'Preferred tutor: ${m['preferred_tutor_gender']}'),
            if (m['budget'] != null)
              _row(Icons.payments_outlined, 'Budget: ${m['budget']}'),
            if (date.isNotEmpty)
              _row(Icons.schedule_outlined, date.substring(0, date.length > 10 ? 10 : date.length)),
            if (canAct && requestId != 0 && (isPending || canAssign)) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (isPending) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final staff = Provider.of<StaffProvider>(
                              context,
                              listen: false);
                          _act(
                              () => staff
                                  .approveGuardianRequest(requestId),
                              'Could not approve the request');
                        },
                        icon: const Icon(Icons.check_circle_outline,
                            size: 18),
                        label: const Text('Approve'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final staff = Provider.of<StaffProvider>(
                              context,
                              listen: false);
                          _act(
                              () => staff
                                  .rejectGuardianRequest(requestId),
                              'Could not reject the request');
                        },
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Reject'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44)),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (canAssign)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _assignTeacher(requestId),
                        icon: const Icon(
                            Icons.assignment_turned_in_outlined,
                            size: 18),
                        label: const Text('Assign Teacher'),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44)),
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
