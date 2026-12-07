import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';

/// Teacher detail: CV fields + 'View CV' button. The CV URL comes
/// from GET /staff/teachers/{id}/cv ({success, cv_url}); when the
/// server returns 404 the button shows 'No CV on file' honestly.
class StaffTeacherDetailScreen extends StatefulWidget {
  final int teacherId;
  final String title;

  const StaffTeacherDetailScreen({
    super.key,
    required this.teacherId,
    required this.title,
  });

  @override
  State<StaffTeacherDetailScreen> createState() =>
      _StaffTeacherDetailScreenState();
}

class _StaffTeacherDetailScreenState extends State<StaffTeacherDetailScreen> {
  Map<String, dynamic>? _teacher;
  bool _loading = true;
  String? _error;
  bool _openingCv = false;
  String? _cvMessage;
  bool _notifying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getTeacherDetail(widget.teacherId);
    if (!mounted) return;
    if (res['success'] == true) {
      final t = res['teacher'] ?? res['data'];
      setState(() {
        _teacher = t is Map ? Map<String, dynamic>.from(t) : {};
        _loading = false;
      });
    } else {
      setState(() {
        _error =
            res['message']?.toString() ?? 'Could not load this teacher.';
        _loading = false;
      });
    }
  }

  int? _tuitionId() {
    final v = _teacher?['tuition_id'];
    if (v is int) return v == 0 ? null : v;
    final n = int.tryParse('$v');
    return (n == null || n == 0) ? null : n;
  }

  /// M35 — Notify this teacher: writes a row to their
  /// teacher_notifications inbox (same table the teacher panel
  /// reads). No SMS — there is no SMS gateway; the tray push comes
  /// from the existing FCM flow.
  Future<void> _notifyTeacher() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notify Teacher'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g. New tuition near you',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Message',
                hintText: 'Write the message for the teacher…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Notify')),
        ],
      ),
    );
    if (send != true || !mounted) return;
    final title = titleCtrl.text.trim();
    final body = bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and message are required.')),
      );
      return;
    }
    setState(() => _notifying = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.notifyTeacher(widget.teacherId,
        title: title, body: body, tuitionId: _tuitionId());
    if (!mounted) return;
    setState(() => _notifying = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (res['success'] == true
                ? 'Teacher notified'
                : 'Could not notify the teacher')),
        backgroundColor: res['success'] == true
            ? AppTheme.successColor
            : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _viewCv() async {    setState(() {
      _openingCv = true;
      _cvMessage = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getTeacherCv(widget.teacherId);
    if (!mounted) return;
    setState(() => _openingCv = false);
    final url = (res['cv_url'] ?? res['url'] ?? '').toString();
    if (res['success'] == true && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        setState(() => _cvMessage = 'Could not open the CV.');
      }
      return;
    }
    setState(() => _cvMessage =
        res['message']?.toString() ?? 'No CV on file');
  }

  @override
  Widget build(BuildContext context) {
    final t = _teacher ?? {};
    final name =
        (t['name'] ?? t['full_name'] ?? t['teacher_name'] ?? 'Teacher')
            .toString();
    final phone = (t['phone'] ?? t['phone_number'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const SectionHeader(
                          eyebrow: 'Teacher', title: 'Teacher Details'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          children: [
                            _row(Icons.person_outline, 'Name', name),
                            _row(Icons.confirmation_number_outlined, 'Code',
                                t['teacher_code'] ?? t['code']),
                            if (phone.isNotEmpty)
                              _row(Icons.phone_outlined, 'Phone',
                                  maskPhone(phone)),
                            _row(Icons.email_outlined, 'Email', t['email']),
                            _row(Icons.school_outlined, 'University',
                                t['university']),
                            _row(Icons.menu_book_outlined, 'Department',
                                t['department']),
                            _row(Icons.person_outline, 'Gender', t['gender']),
                            _row(Icons.menu_book_outlined, 'Subjects',
                                t['subjects'] ??
                                    t['prefered_subjects'] ??
                                    t['preferred_subjects']),
                            _row(Icons.place_outlined, 'Area',
                                [t['area'], t['city']]
                                    .where((e) => e != null)
                                    .join(', ')),
                            _row(Icons.work_outline, 'Experience',
                                t['experience']),
                            _row(Icons.payments_outlined, 'Expected Salary',
                                t['expected_salary'] ?? t['salary']),
                            _row(Icons.info_outline, 'Status', t['status']),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'CV', title: 'Curriculum Vitae'),
                      const SizedBox(height: AppTheme.gapMd),
                      LoadingButton(
                        label: _openingCv ? 'Opening…' : 'View CV',
                        loading: _openingCv,
                        onPressed: _openingCv ? null : _viewCv,
                        icon: Icons.description_outlined,
                      ),
                      if (_cvMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _cvMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppTheme.slate, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Notify', title: 'Notify Teacher'),
                      const SizedBox(height: AppTheme.gapMd),
                      LoadingButton(
                        label: _notifying ? 'Notifying…' : 'Notify Teacher',
                        loading: _notifying,
                        onPressed: _notifying ? null : _notifyTeacher,
                        icon: Icons.notifications_outlined,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sends a message to this teacher\'s app inbox.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppTheme.slate, fontSize: 12),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Chat', title: 'Message'),
                      const SizedBox(height: AppTheme.gapMd),
                      // Per-teacher chat (M16): thread of the teacher's
                      // latest assignment. No assignment yet => disabled.
                      LoadingButton(
                        label: 'Message',
                        loading: false,
                        onPressed: _tuitionId() == null
                            ? null
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      tuitionId: _tuitionId()!,
                                      title:
                                          'Chat with ${name.toString()}',
                                      role: ChatRole.staff,
                                    ),
                                  ),
                                ),
                        icon: Icons.chat_bubble_outline,
                      ),
                      if (_tuitionId() == null) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'No tuition assigned to this teacher yet, so there is no chat thread to open.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppTheme.slate, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _row(IconData icon, String label, dynamic value) {
    final v = (value == null || value.toString().isEmpty)
        ? '—'
        : value.toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.sage),
          const SizedBox(width: 10),
          SizedBox(
            width: 80,
            child: Text('$label:',
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slate,
                    fontSize: 13)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
