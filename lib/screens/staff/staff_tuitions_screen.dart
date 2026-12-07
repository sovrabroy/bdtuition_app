import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';
import 'staff_lead_detail_screen.dart';
import 'staff_tuition_form_screen.dart';

/// Staff tuitions list: all recent tuitions from the live staff API.
/// Tap a tuition to open its details; the pencil opens the edit form,
/// and "New Tuition" creates one (always as a New lead).
class StaffTuitionsScreen extends StatefulWidget {
  const StaffTuitionsScreen({super.key});

  @override
  State<StaffTuitionsScreen> createState() => _StaffTuitionsScreenState();
}

class _StaffTuitionsScreenState extends State<StaffTuitionsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTuitions();
    });
  }

  Future<void> _openForm([Map<String, dynamic>? tuition]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StaffTuitionFormScreen(tuition: tuition),
      ),
    );
    if (saved == true && mounted) {
      Provider.of<StaffProvider>(context, listen: false).loadTuitions();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add_outlined, size: 19),
                  label: const Text('New Tuition'),
                  style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 46)),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: staff.loadTuitions,
                child: staff.tuitionsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : staff.tuitions.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 48),
                              staff.error != null
                                  ? ErrorStateView(
                                      message: staff.error!,
                                      onRetry: staff.loadTuitions)
                                  : EmptyState(
                                      icon: Icons.school_outlined,
                                      title: 'No tuitions found',
                                      message:
                                          'Tuitions will appear here once guardians post them — or create one with New Tuition.',
                                      action: OutlinedButton.icon(
                                        onPressed: staff.loadTuitions,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Refresh'),
                                      ),
                                    ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: staff.tuitions.length,
                            itemBuilder: (context, i) =>
                                _card(staff.tuitions[i]),
                          ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final code = (m['tuition_code'] ?? m['code'] ?? '').toString();
    final status = (m['status'] ?? '').toString();
    final id = m['id'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        // A tuition IS a lead: tapping opens the same View Details
        // (call, approve, assign) as from the Leads tab.
        onTap: id == null
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffLeadDetailScreen(
                      leadId: id is int ? id : int.tryParse('$id') ?? 0,
                      leadTitle: code.isEmpty ? 'Tuition' : code,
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
                    code.isEmpty ? 'Tuition' : code,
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
                IconButton(
                  icon: const Icon(Icons.chat_bubble_outline, size: 20),
                  tooltip: 'Message about this tuition',
                  onPressed: id == null
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                tuitionId:
                                    id is int ? id : int.tryParse('$id') ?? 0,
                                title: code.isEmpty
                                    ? 'Tuition Chat'
                                    : 'Chat — $code',
                                role: ChatRole.staff,
                              ),
                            ),
                          ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: 'Edit tuition',
                  onPressed: () => _openForm(
                      Map<String, dynamic>.from(m)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['prefered_subjects'] != null || m['subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${m['prefered_subjects'] ?? m['subjects']}'),
            if (m['area'] != null || m['city'] != null)
              _row(Icons.place_outlined,
                  [m['area'], m['city']].where((e) => e != null).join(', ')),
            if (m['salary'] != null)
              _row(Icons.payments_outlined, 'Salary ৳${m['salary']}'),
            if (m['gurdian_name'] != null)
              _row(Icons.person_outline, 'Guardian: ${m['gurdian_name']}'),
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
