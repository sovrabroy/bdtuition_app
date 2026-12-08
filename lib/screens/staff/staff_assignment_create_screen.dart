import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../../widgets/no_app_access.dart';

/// Standalone assignment create screen (M19): pick a tuition and a
/// teacher and create the assignment directly — not only via the
/// My Tuition assign flow.
///
/// Creating an assignment automatically sets the lead status to Booked
/// (server-side, createAssignment) — staff never set Booked by hand,
/// and there is no status field here at all.
///
/// The My Tuition flow (Call -> Approve -> Assign, with its 422 guards
/// on the my-tuitions endpoints) is untouched: this screen uses the
/// same POST /staff/assignments endpoint the lead-detail assign flow
/// uses. By default only Available (approved) tuitions are offered;
/// assigning any other status asks for confirmation first, because
/// the office flow is to approve a tuition before assigning a teacher.
class StaffAssignmentCreateScreen extends StatefulWidget {
  const StaffAssignmentCreateScreen({super.key});

  @override
  State<StaffAssignmentCreateScreen> createState() =>
      _StaffAssignmentCreateScreenState();
}

class _StaffAssignmentCreateScreenState
    extends State<StaffAssignmentCreateScreen> {
  int? _tuitionId;
  int? _teacherId;
  bool _onlyAvailable = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadTuitions();
      staff.loadTeachers();
    });
  }

  List<Map<String, dynamic>> _tuitions(StaffProvider staff) {
    final all = staff.tuitions
        .map((t) => t as Map<String, dynamic>? ?? {})
        .toList();
    if (!_onlyAvailable) return all;
    return all
        .where((t) =>
            (t['status'] ?? '').toString().toLowerCase() == 'available')
        .toList();
  }

  String _tuitionLabel(Map<String, dynamic> t) {
    final code = (t['tuition_code'] ?? t['code'] ?? '').toString();
    final name = (t['gurdian_name'] ?? t['guardian_name'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    final subjects =
        (t['prefered_subjects'] ?? t['subjects'] ?? '').toString();
    final head = code.isEmpty ? (name.isEmpty ? 'Tuition' : name) : code;
    final bits = [
      if (name.isNotEmpty && code.isNotEmpty) name,
      if (subjects.isNotEmpty) subjects,
      if (status.isNotEmpty) '($status)',
    ];
    return bits.isEmpty ? head : '$head — ${bits.join(' ')}';
  }

  Future<void> _create() async {
    if (_tuitionId == null || _teacherId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a tuition and a teacher first.')),
      );
      return;
    }
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final tuition = staff.tuitions
        .map((t) => t as Map<String, dynamic>? ?? {})
        .firstWhere((t) {
      final id = t['id'];
      return (id is int ? id : int.tryParse('$id')) == _tuitionId;
    }, orElse: () => {});
    final status = (tuition['status'] ?? '').toString().toLowerCase();
    if (status.isNotEmpty && status != 'available') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tuition is not Available yet?'),
          content: Text(
              'This tuition is "$status". The office flow is Call -> '
              'Approve -> Assign. Assigning now will still set the lead '
              'to Booked automatically. Assign anyway?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Assign Anyway')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _creating = true);
    final res = await staff.assignTeacher(
        tuitionId: _tuitionId!, teacherId: _teacherId!);
    if (!mounted) return;
    setState(() => _creating = false);
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success
                ? 'Teacher assigned — lead is now Booked'
                : 'Could not create the assignment')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (success) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = Provider.of<StaffProvider>(context)
        .hasPermission('app.assignment_create');
    if (!canCreate) {
      return Scaffold(
        appBar: AppBar(title: const Text('New Assignment')),
        body: const Center(child: NoAppAccessNote()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('New Assignment')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          final tuitions = _tuitions(staff);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader(
                eyebrow: 'Assignment',
                title: 'Create Assignment',
                subtitle:
                    'Pick a tuition and a teacher. The lead becomes Booked automatically — staff never set Booked by hand.',
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (staff.tuitionsLoading || staff.teachersLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                SwitchListTile(
                  title: const Text('Only Available tuitions',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Approved tuitions only — turn off to see every tuition.',
                      style: TextStyle(fontSize: 12)),
                  value: _onlyAvailable,
                  onChanged: (v) => setState(() {
                    _onlyAvailable = v;
                    _tuitionId = null;
                  }),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _tuitionId,
                  decoration: const InputDecoration(
                    labelText: 'Tuition',
                    border: OutlineInputBorder(),
                  ),
                  items: tuitions.map((t) {
                    final id = t['id'];
                    return DropdownMenuItem<int>(
                      value: id is int ? id : int.tryParse('$id') ?? 0,
                      child: Text(_tuitionLabel(t),
                          overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _tuitionId = v),
                ),
                if (tuitions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'No tuitions match. Turn off "Only Available" or refresh the tuition list.',
                      style: TextStyle(color: AppTheme.slate, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: _teacherId,
                  decoration: const InputDecoration(
                    labelText: 'Teacher',
                    border: OutlineInputBorder(),
                  ),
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
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _teacherId = v),
                ),
                const SizedBox(height: 24),
                LoadingButton(
                  label: 'Create Assignment',
                  loading: _creating,
                  onPressed: _create,
                  icon: Icons.assignment_turned_in_outlined,
                ),
              ],
              if (staff.error != null) ...[
                const SizedBox(height: 16),
                ErrorStateView(
                  message: staff.error!,
                  onRetry: () {
                    staff.loadTuitions();
                    staff.loadTeachers();
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
