import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Staff teachers list: every teacher the staff member can assign to a
/// tuition. Read from the live staff API; empty = honestly empty.
class StaffTeachersScreen extends StatefulWidget {
  const StaffTeachersScreen({super.key});

  @override
  State<StaffTeachersScreen> createState() => _StaffTeachersScreenState();
}

class _StaffTeachersScreenState extends State<StaffTeachersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Teachers')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: staff.loadTeachers,
            child: staff.teachersLoading
                ? const Center(child: CircularProgressIndicator())
                : staff.teachers.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 48),
                          staff.error != null
                              ? ErrorStateView(
                                  message: staff.error!,
                                  onRetry: staff.loadTeachers)
                              : EmptyState(
                                  icon: Icons.people_outline,
                                  title: 'No teachers found',
                                  message:
                                      'Teachers will appear here once they register.',
                                  action: OutlinedButton.icon(
                                    onPressed: staff.loadTeachers,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Refresh'),
                                  ),
                                ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: staff.teachers.length,
                        itemBuilder: (context, i) =>
                            _card(staff.teachers[i]),
                      ),
          );
        },
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final name = (m['name'] ?? m['full_name'] ?? m['teacher_name'] ?? 'Teacher')
        .toString();
    final code = (m['teacher_code'] ?? m['code'] ?? '').toString();
    final phone = (m['phone'] ?? m['phone_number'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppTheme.sageSoft,
                  child: const Icon(Icons.person,
                      size: 26, color: AppTheme.forest),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800)),
                      if (code.isNotEmpty)
                        Text('Code: $code',
                            style: const TextStyle(
                                color: AppTheme.slate, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 6),
              _row(Icons.phone_outlined, maskPhone(phone)),
            ],
            if (m['university'] != null)
              _row(Icons.school_outlined, '${m['university']}'),
            if (m['department'] != null)
              _row(Icons.menu_book_outlined, '${m['department']}'),
            if (m['gender'] != null)
              _row(Icons.person_outline, 'Gender: ${m['gender']}'),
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
