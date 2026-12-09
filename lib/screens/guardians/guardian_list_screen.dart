import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api_config.dart';
import '../../config/theme.dart';
import '../../providers/teacher_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';

class GuardianListScreen extends StatefulWidget {
  const GuardianListScreen({super.key});

  @override
  State<GuardianListScreen> createState() => _GuardianListScreenState();
}

class _GuardianListScreenState extends State<GuardianListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      provider.loadGuardians();
      // Active Tuitions count comes from the dashboard payload — moved here
      // from the dashboard screen.
      if (provider.dashboardData == null) {
        provider.loadDashboard();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Active Tuitions summary — moved here from the dashboard.
        Consumer<TeacherProvider>(
          builder: (context, provider, _) {
            final active = provider.dashboardData?['active_assignments'] ?? 0;
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                boxShadow: AppTheme.heroShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.school_outlined,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ACTIVE TUITIONS',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.72),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Your assigned students',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$active',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        Expanded(child: _buildGuardianList()),
      ],
    );
  }

  Widget _buildGuardianList() {
    return Consumer<TeacherProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.guardians.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.error != null && provider.guardians.isEmpty) {
          return ErrorStateView(
            message: provider.error!,
            onRetry: () => provider.loadGuardians(),
          );
        }

        if (provider.guardians.isEmpty) {
          return const EmptyState(
            icon: Icons.people_outline,
            title: 'No assigned guardians yet',
            message: 'Apply for tuitions to get assigned to guardians.',
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.loadGuardians(),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: provider.guardians.length,
            itemBuilder: (context, index) {
              final guardian = provider.guardians[index];
              return _GuardianCard(
                guardian: guardian,
                onTap: () => _showGuardianDetails(guardian),
                onCall: () => _callGuardian(guardian),
                onMessage: () => _openChat(guardian),
              );
            },
          ),
        );
      },
    );
  }

  void _showGuardianDetails(Map<String, dynamic> guardian) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final details =
        await provider.getGuardianDetails(guardian['assignment_id'] ?? guardian['id']);

    if (!mounted) return;
    Navigator.pop(context); // dismiss loading

    if (details == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to load guardian details'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: ListView(
                controller: scrollController,
                children: [
                  // Header
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const Text(
                    'Guardian Details',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),

                  // Tuition info
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.sageSoft,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusMd),
                    ),
                    child: Column(
                      children: [
                        _DetailItem('Tuition Code',
                            details['tuition_code'] ?? 'N/A'),
                        _DetailItem(
                            'Status', details['status'] ?? 'N/A'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Guardian info. The phone number is intentionally NOT
                  // shown — the teacher can only reach the guardian through the
                  // masked "Call Guardian" button, which routes via Issabel so
                  // the real number is never exposed.
                  _DetailItem('Guardian Name',
                      details['guardian_name'] ?? 'N/A'),
                  _DetailItem('Address',
                      details['address'] ?? 'N/A'),
                  _DetailItem('Area',
                      '${details['area'] ?? ''}, ${details['city'] ?? ''}'),
                  const Divider(height: 24),

                  // Tuition details
                  _DetailItem('Class', details['class'] ?? 'N/A'),
                  _DetailItem('Subject', details['subject'] ?? 'N/A'),
                  _DetailItem('Medium', details['medium'] ?? 'N/A'),
                  _DetailItem(
                      'Salary', '৳${details['salary'] ?? '0'}/month'),
                  _DetailItem('Days/Week',
                      '${details['day_per_week'] ?? 'N/A'}'),
                  const SizedBox(height: 16),

                  // Call button — masked call via Issabel.
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _callGuardian(guardian);
                      },
                      icon: const Icon(Icons.call),
                      label: const Text('Call Guardian'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Task 10: send MY CV to the guardian from the official
                  // number + read the guardian's replies. The guardian's
                  // number is never shown.
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _sendCv(guardian);
                          },
                          icon: const Icon(Icons.send_outlined),
                          label: const Text('CV পাঠান'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showGuardianChat(guardian);
                          },
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('Chat দেখুন'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Close button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Task 10: send MY CV to this guardian from the BDTuition
  /// official WhatsApp number. The guardian's number is never shown.
  Future<void> _sendCv(Map<String, dynamic> guardian) async {
    final assignmentId = guardian['assignment_id'] ?? guardian['id'];
    if (assignmentId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('CV পাঠান'),
        content: const Text(
          'আপনার সিভি অভিভাবকের নম্বরে অফিসিয়াল WhatsApp নম্বর থেকে পাঠানো হবে। অভিভাবকের নম্বর দেখা যাবে না।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('পাঠান'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final res = await provider.sendCvToGuardian(assignmentId as int);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text((res['message'] ?? 'Could not send the CV').toString()),
        backgroundColor:
            res['success'] == true ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  /// Task 10: show the WhatsApp thread with the guardian, like chat
  /// details — sent CV + the guardian's replies.
  Future<void> _showGuardianChat(Map<String, dynamic> guardian) async {
    final assignmentId = guardian['assignment_id'] ?? guardian['id'];
    if (assignmentId == null) return;
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final res = await provider.guardianChat(assignmentId as int);
    if (!mounted) return;
    if (res['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['message'] ?? 'Could not load the chat').toString()),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    final messages = (res['messages'] as List?) ?? [];
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Guardian Chat (${res['guardian_masked'] ?? ''})'),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: messages.isEmpty
              ? const Text('এই অভিভাবকের সঙ্গে এখনো কোনো WhatsApp মেসেজ নেই।')
              : ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (c, i) {
                    final m =
                        Map<String, dynamic>.from(messages[i] as Map);
                    final fromMe = m['from_me'] == true;
                    return Align(
                      alignment: fromMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: fromMe
                              ? const Color(0xFFDCF8C6)
                              : const Color(0xFFF1F1F1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((m['text'] ?? '').toString()),
                            const SizedBox(height: 2),
                            Text(
                              '${fromMe ? 'আপনি (BDTuition)' : 'Guardian'} • ${m['time'] ?? ''}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Web Call to the guardian (direct browser call, like the dealer web
  /// call). The old Issabel bridge is GONE: it rang the teacher's own
  /// mobile via the paid trunk first and billed that leg on EVERY dial,
  /// even when the guardian never picked up - 10 dials = 10x charge.
  /// Now the teacher's browser IS the phone (own WebRTC extension
  /// webrtc-3001..3999): the PBX rings the browser and connects straight
  /// to the guardian, and the guardian trunk leg is dialled only after
  /// the teacher answers. The guardian's number is never shown to the
  /// teacher - the web page only ever receives a masked number.
  void _callGuardian(Map<String, dynamic> guardian) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.call, color: AppTheme.successColor),
            SizedBox(width: 8),
            Text('Web Call Guardian'),
          ],
        ),
        content: const Text(
          'The call opens in your browser - your browser is the phone. '
          'Allow the microphone when asked, then press Call: the guardian '
          'will be rung directly. No charge for your own phone on every '
          'dial any more. The guardian\'s number stays private.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Call'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final token = ApiService().token;
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are not logged in. Log in again and try.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final assignmentId = guardian['assignment_id'] ?? guardian['id'];
    final uri = Uri.parse(
        ApiConfig.teacherWebCallUrl(int.tryParse('$assignmentId') ?? 0, token));
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the web call. Try again.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  /// Opens the per-tuition chat thread (audit item 14). The thread is keyed
  /// by tuition_id, which the guardians list payload does not always carry —
  /// so it is resolved from the guardian-details endpoint first (which
  /// returns the tuition record). If the server never returns a tuition id,
  /// the chat is honestly unavailable instead of opening a thread against a
  /// guessed id.
  void _openChat(Map<String, dynamic> guardian) async {
    int? tuitionId = _asInt(guardian['tuition_id']);
    tuitionId ??= _asInt((guardian['tuition'] as Map?)?['id']);
    if (tuitionId == null) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      final details = await provider
          .getGuardianDetails(guardian['assignment_id'] ?? guardian['id']);
      tuitionId = _asInt(details?['tuition_id']);
      tuitionId ??= _asInt((details?['tuition'] as Map?)?['id']);
    }
    if (!mounted) return;
    if (tuitionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Chat is not available for this tuition yet — the server did not return a tuition link.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    final code = (guardian['tuition_code'] ?? '').toString();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          tuitionId: tuitionId!,
          title: code.isEmpty ? 'Tuition Chat' : 'Chat · $code',
        ),
      ),
    );
  }

  /// Parses a log id that may arrive as an int or a numeric string.
  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }

}

class _GuardianCard extends StatelessWidget {
  final Map<String, dynamic> guardian;
  final VoidCallback onTap;
  final VoidCallback onCall;
  final VoidCallback onMessage;

  const _GuardianCard({
    required this.guardian,
    required this.onTap,
    required this.onCall,
    required this.onMessage,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final code = (guardian['tuition_code'] ?? '').toString();
    final status = (guardian['status'] ?? '').toString();
    final location = [guardian['area'], guardian['city']]
        .map((e) => (e ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .join(', ');
    final statusColor = _getStatusColor(status);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: code + status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (code.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.sageSoft,
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusSm),
                      ),
                      child: Text(
                        code,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.forest,
                          fontSize: 12.5,
                          letterSpacing: 0.4,
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  if (status.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusSm),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Location
              if (location.isNotEmpty) ...[
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 16, color: AppTheme.slate),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        style: textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              // Salary + class
              Row(
                children: [
                  Text(
                    '৳${guardian['salary'] ?? '0'}/month',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.forest,
                      fontSize: 15,
                    ),
                  ),
                  const Spacer(),
                  if ((guardian['class'] ?? '').toString().trim().isNotEmpty)
                    Text(
                      'Class ${guardian['class']}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.slate,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('Details'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onCall,
                      icon: const Icon(Icons.call, size: 18),
                      label: const Text('Call Guardian'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 46),
                        textStyle: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // In-app chat with the guardian / staff about this tuition
              // (one thread per tuition — audit item 14).
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onMessage,
                  icon: const Icon(Icons.chat_bubble_outline_rounded,
                      size: 18),
                  label: const Text('Message'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: AppTheme.forest,
                    side: BorderSide(
                        color: AppTheme.forest.withOpacity(0.35)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'active':
      case 'confirmed':
        return AppTheme.successColor;
      case 'pending':
        return AppTheme.warningColor;
      case 'cancelled':
      case 'rejected':
        return AppTheme.errorColor;
      default:
        return AppTheme.textSecondary;
    }
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.slate,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
