import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Guardian tutor requests: guardians who applied for a tutor and are
/// waiting for staff to act. Read from the live staff API.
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
      Provider.of<StaffProvider>(context, listen: false)
          .loadGuardianRequests();
    });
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
    final name = (m['guardian_name'] ?? m['name'] ?? 'Guardian').toString();
    final status = (m['status'] ?? '').toString();
    final date = (m['created_at'] ?? '').toString();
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
            if (m['phone'] != null || m['guardian_phone'] != null)
              _row(Icons.phone_outlined,
                  '${m['phone'] ?? m['guardian_phone']}'),
            if (m['subjects'] != null || m['preferred_subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${m['subjects'] ?? m['preferred_subjects']}'),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['preferred_tutor_gender'] != null)
              _row(Icons.person_outline,
                  'Preferred tutor: ${m['preferred_tutor_gender']}'),
            if (date.isNotEmpty)
              _row(Icons.schedule_outlined, date.substring(0, date.length > 10 ? 10 : date.length)),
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
