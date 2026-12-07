import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/guardian_provider.dart';
import '../../widgets/premium.dart';
import 'guardian_apply_screen.dart';

/// Guardian's own tutor requests + the reviews they have left.
/// Both lists come from the live API; an empty list is shown honestly with
/// a refresh button — never mock data.
class GuardianRequestsScreen extends StatefulWidget {
  const GuardianRequestsScreen({super.key});

  @override
  State<GuardianRequestsScreen> createState() => _GuardianRequestsScreenState();
}

class _GuardianRequestsScreenState extends State<GuardianRequestsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final g = Provider.of<GuardianProvider>(context, listen: false);
      g.getMyRequests();
      g.getMyReviews();
    });
  }

  Future<void> _refresh() async {
    final g = Provider.of<GuardianProvider>(context, listen: false);
    await Future.wait([g.getMyRequests(), g.getMyReviews()]);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GuardianProvider>(
      builder: (context, guardian, _) {
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader(
                eyebrow: 'Tutor Requests',
                title: 'My Requests',
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.requestsLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (guardian.requests.isEmpty)
                EmptyState(
                  icon: Icons.assignment_outlined,
                  title: 'No tutor requests yet',
                  message: guardian.error ??
                      'You have not submitted any tutor request yet. '
                          'Tap below to apply for a tutor.',
                  action: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const GuardianApplyScreen()),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Apply for Tutor'),
                  ),
                )
              else
                ...guardian.requests.map(_requestCard),
              const SizedBox(height: AppTheme.gapXl),
              const SectionHeader(
                eyebrow: 'Feedback',
                title: 'My Reviews',
              ),
              const SizedBox(height: AppTheme.gapMd),
              if (guardian.reviewsLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (guardian.reviews.isEmpty)
                const EmptyState(
                  icon: Icons.star_outline,
                  title: 'No reviews yet',
                  message: 'Reviews you leave for your tutor will appear here.',
                )
              else
                ...guardian.reviews.map(_reviewCard),
            ],
          ),
        );
      },
    );
  }

  Widget _requestCard(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final status = (m['status'] ?? 'pending').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${m['student_class'] ?? 'Tutor request'}'
                    '${m['subjects'] != null ? ' — ${m['subjects']}' : ''}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                _statusChip(status),
              ],
            ),
            const SizedBox(height: 8),
            if (m['city'] != null || m['area'] != null)
              _row(Icons.place_outlined,
                  [m['area'], m['city']].where((e) => e != null).join(', ')),
            if (m['budget'] != null) _row(Icons.payments_outlined, 'Budget ৳${m['budget']}'),
            if (m['note'] != null && m['note'].toString().isNotEmpty)
              _row(Icons.notes_outlined, m['note'].toString()),
            if (m['created_at'] != null)
              _row(Icons.schedule_outlined, m['created_at'].toString().substring(0, 10)),
          ],
        ),
      ),
    );
  }

  Widget _reviewCard(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final rating = (m['rating'] is num) ? (m['rating'] as num).toInt() : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(
                5,
                (i) => Icon(
                  i < rating ? Icons.star : Icons.star_border,
                  size: 18,
                  color: AppTheme.gold,
                ),
              ),
            ),
            if (m['comment'] != null && m['comment'].toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(m['comment'].toString()),
            ],
            if (m['created_at'] != null) ...[
              const SizedBox(height: 6),
              Text(
                m['created_at'].toString().substring(0, 10),
                style: const TextStyle(color: AppTheme.slate, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color c = AppTheme.textSecondary;
    if (s.contains('pending') || s.contains('processing')) c = AppTheme.warningColor;
    if (s.contains('done') || s.contains('complete')) c = AppTheme.successColor;
    if (s.contains('cancel')) c = AppTheme.errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _row(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
