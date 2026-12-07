import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';
import 'guardian_review_screen.dart';

/// My Teachers — the teacher(s) assigned to this guardian's tuitions,
/// loaded by [GuardianProvider.loadMyTeachers] (GET /guardian/teachers).
/// Previously the data was loaded but no screen ever displayed it; the
/// home tab only showed the same cards inline. This is the dedicated
/// screen, reachable from the guardian bottom navigation.
class GuardianTeachersScreen extends StatefulWidget {
  const GuardianTeachersScreen({super.key});

  @override
  State<GuardianTeachersScreen> createState() =>
      _GuardianTeachersScreenState();
}

class _GuardianTeachersScreenState extends State<GuardianTeachersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<GuardianProvider>(context, listen: false).loadMyTeachers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GuardianProvider>(
      builder: (context, guardian, _) {
        return RefreshIndicator(
          onRefresh: guardian.loadMyTeachers,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader(
                eyebrow: 'Your Tutors',
                title: 'My Teachers',
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.teachersLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (guardian.teachers.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No tutor assigned yet',
                    message: guardian.error ??
                        'Once a tutor is appointed to your number, they will appear here.',
                    action: OutlinedButton.icon(
                      onPressed: guardian.loadMyTeachers,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh'),
                    ),
                  ),
                )
              else
                ...guardian.teachers.map(_teacherCard),
              if (guardian.error != null && guardian.teachers.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ErrorStateView(
                      message: guardian.error!,
                      onRetry: guardian.loadMyTeachers),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _teacherCard(dynamic item) {
    final teacher = item['teacher'] as Map<String, dynamic>?;
    final tuition = item['tuition'] as Map<String, dynamic>?;
    final photo = ApiConfig.resolveImageUrl(teacher?['photo']);
    final name = teacher?['name'] ?? 'Teacher';
    final teacherId = teacher?['id'];
    final teacherIdInt =
        teacherId is int ? teacherId : int.tryParse('$teacherId');
    final tuitionId = tuition?['id'];
    final tuitionIdInt =
        tuitionId is int ? tuitionId : int.tryParse('$tuitionId');

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppTheme.sageSoft,
                  backgroundImage: photo != null ? NetworkImage(photo) : null,
                  child: photo == null
                      ? const Icon(Icons.person,
                          size: 30, color: AppTheme.forest)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (teacher?['code'] != null) ...[
                        const SizedBox(height: 2),
                        Text('Code: ${teacher!['code']}',
                            style: const TextStyle(
                                color: AppTheme.slate, fontSize: 13)),
                      ],
                      if (item['status'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: _statusChip(item['status'].toString()),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            const HairlineDivider(),
            const SizedBox(height: AppTheme.gapSm),
            if (teacher?['phone'] != null)
              _row(Icons.phone_outlined, 'Phone',
                  teacher!['phone'].toString()),
            if (teacher?['university'] != null)
              _row(Icons.school_outlined, 'University',
                  teacher!['university'].toString()),
            if (teacher?['department'] != null)
              _row(Icons.menu_book_outlined, 'Department',
                  teacher!['department'].toString()),
            if (tuition?['subjects'] != null)
              _row(Icons.book_outlined, 'Subjects',
                  tuition!['subjects'].toString()),
            if (tuition?['class'] != null)
              _row(Icons.grade_outlined, 'Class', tuition!['class'].toString()),
            if (tuition?['tuition_code'] != null)
              _row(Icons.confirmation_number_outlined, 'Tuition',
                  tuition!['tuition_code'].toString()),
            if (tuition?['salary'] != null)
              _row(Icons.payments_outlined, 'Salary',
                  '৳${tuition!['salary']}'),
            if (item['due_amount'] != null)
              _row(Icons.account_balance_wallet_outlined, 'Due',
                  '৳${item['due_amount']}'),
            if (item['next_payment'] != null)
              _row(Icons.event_outlined, 'Next payment',
                  item['next_payment'].toString()),
            const SizedBox(height: AppTheme.gapMd),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: teacherIdInt == null
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => GuardianReviewScreen(
                                  teacherId: teacherIdInt,
                                  teacherName: name.toString(),
                                  assignmentId: item['assignment_id'] is int
                                      ? item['assignment_id']
                                      : int.tryParse(
                                          '${item['assignment_id']}'),
                                ),
                              ),
                            ),
                    icon: const Icon(Icons.star_outline, size: 18),
                    label: const Text('Review'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  // Per-tuition chat (messaging_backend/): one thread per
                  // tuition, shared by teacher / guardian / staff. The
                  // tuition id comes from GET /guardian/teachers.
                  child: OutlinedButton.icon(
                    onPressed: tuitionIdInt == null
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  tuitionId: tuitionIdInt,
                                  title: 'Chat with ${name.toString()}',
                                  role: ChatRole.guardian,
                                ),
                              ),
                            ),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Message'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color c = AppTheme.textSecondary;
    if (s.contains('active') || s.contains('confirm')) {
      c = AppTheme.successColor;
    }
    if (s.contains('pending')) c = AppTheme.warningColor;
    if (s.contains('cancel')) c = AppTheme.errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          Text('$label:  ',
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.slate,
                  fontSize: 13)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.ink,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
