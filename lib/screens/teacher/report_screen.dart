import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/teacher_provider.dart';
import '../../widgets/premium.dart';

/// Reports screen (audit item 16).
///
/// Lists the teacher's submitted reports (GET /reports, already in
/// TeacherProvider.loadReports) and lets the teacher submit a new one
/// (POST /reports via TeacherProvider.submitReport). The assignment is
/// picked from the teacher's assigned guardians — no free-typed id that
/// could target someone else's assignment.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _reportController = TextEditingController();
  int? _selectedAssignmentId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      provider.loadReports();
      if (provider.guardians.isEmpty) provider.loadGuardians();
    });
  }

  @override
  void dispose() {
    _reportController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _reportController.text.trim();
    if (_selectedAssignmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose the tuition this report is about.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Write your report first.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final ok =
        await provider.submitReport(_selectedAssignmentId!, text);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Report submitted.'
            : 'Could not submit the report. Please try again.'),
        backgroundColor:
            ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) {
      _reportController.clear();
      setState(() => _selectedAssignmentId = null);
      provider.loadReports();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: Consumer<TeacherProvider>(
        builder: (context, provider, _) {
          final reports = provider.reports;
          return RefreshIndicator(
            onRefresh: () => provider.loadReports(),
            color: AppTheme.forest,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Eyebrow('New report'),
                const SizedBox(height: 8),
                const Text(
                  'Report a problem with a tuition — e.g. guardian not responding, wrong address, or a cancelled class.',
                  style: TextStyle(color: AppTheme.slate),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  value: _selectedAssignmentId,
                  decoration: const InputDecoration(
                    labelText: 'Tuition',
                    border: OutlineInputBorder(),
                  ),
                  items: provider.guardians.map((g) {
                    final id = g['assignment_id'] ?? g['id'];
                    final idInt = id is int ? id : int.tryParse('$id');
                    return DropdownMenuItem<int>(
                      value: idInt,
                      child: Text(
                        (g['tuition_code'] ?? 'Tuition $id').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) =>
                      setState(() => _selectedAssignmentId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reportController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Your report',
                    hintText: 'Describe the problem…',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                LoadingButton(
                  label: 'Submit Report',
                  loading: _isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 24),
                const Eyebrow('Submitted reports'),
                const SizedBox(height: 12),
                if (provider.isLoading && reports.isEmpty)
                  const Center(child: CircularProgressIndicator())
                else if (provider.error != null && reports.isEmpty)
                  ErrorStateView(
                    message: provider.error!,
                    onRetry: () => provider.loadReports(),
                  )
                else if (reports.isEmpty)
                  const EmptyState(
                    icon: Icons.report_outlined,
                    title: 'No reports yet',
                    message: 'Reports you submit will appear here.',
                  )
                else
                  ...reports.map((r) {
                    final m = r is Map<String, dynamic>
                        ? r
                        : Map<String, dynamic>.from(r as Map);
                    final text = (m['report'] ?? m['message'] ?? m['body'] ?? '')
                        .toString();
                    final status =
                        (m['status'] ?? '').toString();
                    final created =
                        (m['created_at'] ?? '').toString();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (status.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.sageSoft,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(status,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.forest)),
                              ),
                            if (status.isNotEmpty)
                              const SizedBox(height: 8),
                            Text(text,
                                style: const TextStyle(fontSize: 14.5)),
                            if (created.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(created,
                                  style: const TextStyle(
                                      fontSize: 12, color: AppTheme.muted)),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
