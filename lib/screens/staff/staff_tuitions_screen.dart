import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_lead_detail_screen.dart';

/// Staff tuitions list: all recent tuitions from the live staff API.
/// Read-only in the app.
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

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        return RefreshIndicator(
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
                                    'Tuitions will appear here once guardians post them.',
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
                      itemBuilder: (context, i) => _card(staff.tuitions[i]),
                    ),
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
