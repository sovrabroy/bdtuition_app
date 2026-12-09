import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api_config.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../services/staff_api_service.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Staff assignment detail: which teacher, which tuition, the assignment
/// status — and the comment with the **Cancellation Pending badge next to
/// the comment too** (web task #1: the badge used to show only in the
/// status cell on the web panel, so staff missed it when reading the
/// comment).
class StaffAssignmentDetailScreen extends StatefulWidget {
  final int assignmentId;
  final String title;

  const StaffAssignmentDetailScreen({
    super.key,
    required this.assignmentId,
    required this.title,
  });

  @override
  State<StaffAssignmentDetailScreen> createState() =>
      _StaffAssignmentDetailScreenState();
}

class _StaffAssignmentDetailScreenState
    extends State<StaffAssignmentDetailScreen> {
  Map<String, dynamic>? _assignment;
  List<dynamic> _comments = [];
  List<dynamic> _recordings = [];
  bool _recordingsLoading = false;
  String? _recordingsError;
  bool _loading = true;
  String? _error;
  bool _deciding = false;
  bool _editing = false;
  bool _deleting = false;
  bool _addingComment = false;
  String? _calling; // 'teacher' | 'guardian' while a call is starting
  bool _sendingCv = false; // Task 10: CV send in flight
  bool _chatLoading = false; // Task 10: guardian chat loading
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  bool get _isClosed {
    final s = (_assignment?['status'] ?? '').toString().toLowerCase();
    return s.contains('cancel') || s.contains('complet');
  }

  @override
  void initState() {
    super.initState();
    _load();
    _loadRecordings();
  }

  /// Recordings of the calls about this assignment (M23). The backend
  /// lists the tuition's teacher_call_logs rows and attaches a signed
  /// recording_url per row when the PBX has one; opening the URL
  /// streams the audio (same pattern as the call-logs screen).
  Future<void> _loadRecordings() async {
    setState(() {
      _recordingsLoading = true;
      _recordingsError = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getAssignmentRecordings(widget.assignmentId);
    if (!mounted) return;
    setState(() {
      _recordingsLoading = false;
      if (res['success'] == true) {
        _recordings = (res['recordings'] as List?) ?? [];
      } else {
        _recordingsError =
            res['message']?.toString() ?? 'Could not load recordings.';
      }
    });
  }

  Future<void> _openRecording(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the recording.')),
      );
    }
  }

  /// Masked Issabel call to the assignment's teacher / guardian (M24).
  /// The number is resolved server-side only — the app never sees it
  /// and only shows the backend's message. Numbers on screen stay
  /// masked (01XXX-XXXXXX).
  Future<void> _callParty(String party) async {
    setState(() => _calling = party);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = party == 'teacher'
        ? await staff.callAssignmentTeacher(widget.assignmentId)
        : await staff.callAssignmentGuardian(widget.assignmentId);
    if (!mounted) return;
    setState(() => _calling = null);
    final ok = res['success'] == true;
    _snack(res['message']?.toString(), ok,
        ok ? 'Calling…' : 'Could not start the call');
    if (ok) _loadRecordings();
  }

  /// Task 10: send the assigned tutor's CV to the guardian on
  /// WhatsApp, from the BDTuition official number. The guardian's
  /// number is never shown — the backend only returns the masked form.
  Future<void> _sendCv() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('CV পাঠান'),
        content: const Text(
          'টিউটরের সিভি অভিভাবকের নম্বরে অফিসিয়াল WhatsApp নম্বর থেকে পাঠানো হবে। অভিভাবকের নম্বর দেখা যাবে না।',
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
    setState(() => _sendingCv = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.sendCvToGuardian(widget.assignmentId);
    if (!mounted) return;
    setState(() => _sendingCv = false);
    final ok = res['success'] == true;
    _snack(res['message']?.toString(), ok,
        ok ? 'CV sent.' : 'Could not send the CV');
  }

  /// Task 10: show the WhatsApp thread with the guardian, like chat
  /// details — sent CV/messages + the guardian's replies.
  Future<void> _showGuardianChat() async {
    setState(() => _chatLoading = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.guardianChat(widget.assignmentId);
    if (!mounted) return;
    setState(() => _chatLoading = false);
    if (res['success'] != true) {
      _snack(res['message']?.toString(), false, 'Could not load the chat');
      return;
    }
    final messages = (res['messages'] as List?) ?? [];
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
            'Guardian Chat (${res['guardian_masked'] ?? ''})'),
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
                              '${fromMe ? 'BDTuition (official)' : 'Guardian'} • ${m['time'] ?? ''}',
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

  /// Task 6 (manual): send a WhatsApp message to the assignment's
  /// tutor from the official number.
  Future<void> _whatsappTutor() async {
    final teacher = (_assignment?['teacher'] as Map?) ?? {};
    final teacherId = teacher['id'];
    if (teacherId == null) {
      _snack('No teacher on this assignment.', false);
      return;
    }
    final ctrl = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('WhatsApp Tutor'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'মেসেজ লিখুন…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('পাঠান'),
          ),
        ],
      ),
    );
    if (message == null || message.isEmpty || !mounted) return;
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.whatsappTutor(teacherId as int, message);
    if (!mounted) return;
    final ok = res['success'] == true;
    _snack(res['message']?.toString(), ok,
        ok ? 'WhatsApp sent.' : 'Could not send the WhatsApp');
  }

  /// Web Call to the guardian (direct browser call, like the teacher web
  /// call). The staff member's browser IS the phone (own WebRTC
  /// extension webrtc-1111..1129, or overflow 4001..4999): the PBX rings
  /// the browser and connects straight to the guardian, and the guardian
  /// trunk leg is dialled only after the staff member answers. The old
  /// Issabel bridge ("Call Guardian" above) is UNCHANGED - this is an
  /// additional option for active assignments, not a replacement.
  /// The guardian's number is never shown - the web page only ever
  /// receives a masked number.
  void _webCallGuardian() async {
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

    final token = StaffApiService().token ?? '';
    if (token.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are not logged in. Log in again and try.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final uri = Uri.parse(
        ApiConfig.staffWebCallUrl(widget.assignmentId, token));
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

  Future<void> _decideCancellation(bool approve) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve
            ? 'Approve this cancellation?'
            : 'Reject this cancellation?'),
        content: Text(approve
            ? 'The assignment and the lead will both become Cancelled.'
            : 'The assignment stays active and the lead stays Booked.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deciding = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = approve
        ? await staff.approveCancellation(widget.assignmentId)
        : await staff.rejectCancellation(widget.assignmentId);
    if (!mounted) return;
    setState(() => _deciding = false);
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success
                ? 'Done'
                : 'Could not decide the cancellation')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (success) _load();
  }

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  /// Edit teacher / date / comment. Only for open assignments — never
  /// Booked/Cancelled by hand (no such fields exist here either).
  Future<void> _editAssignment() async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    if (staff.teachers.isEmpty) await staff.loadTeachers();
    if (!mounted) return;
    final a = _assignment ?? {};
    int? selectedTeacherId;
    final currentTeacherId = a['teacher'] is Map
        ? int.tryParse('${(a['teacher'] as Map)['id']}')
        : int.tryParse('${a['teacher_id']}');
    if (currentTeacherId != null) selectedTeacherId = currentTeacherId;
    DateTime? selectedDate;
    final currentDate = (a['date'] ?? a['assigned_date'] ?? '').toString();
    if (currentDate.length >= 10) {
      selectedDate = DateTime.tryParse(currentDate.substring(0, 10));
    }
    final commentCtrl = TextEditingController(
        text: (a['comment'] ?? a['remarks'] ?? '').toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => AlertDialog(
          title: const Text('Edit Assignment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedTeacherId,
                  decoration:
                      const InputDecoration(labelText: 'Teacher'),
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
                      child: Text(name),
                    );
                  }).toList(),
                  onChanged: (v) => setSheet(() => selectedTeacherId = v),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(
                          const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setSheet(() => selectedDate = picked);
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(selectedDate == null
                      ? 'Pick a date'
                      : selectedDate!
                          .toIso8601String()
                          .substring(0, 10)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Comment',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    setState(() => _editing = true);
    final res = await staff.updateAssignment(
      widget.assignmentId,
      teacherId: selectedTeacherId,
      date: selectedDate == null
          ? null
          : selectedDate!.toIso8601String().substring(0, 10),
      comment: commentCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _editing = false);
    final ok = res['success'] == true;
    _snack(res['message']?.toString(), ok,
        ok ? 'Assignment updated' : 'Could not update assignment');
    if (ok) _load();
  }

  Future<void> _deleteAssignment() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this assignment?'),
        content: const Text(
            'The assignment will be deleted. The tuition itself is not deleted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.deleteAssignment(widget.assignmentId);
    if (!mounted) return;
    setState(() => _deleting = false);
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Assignment deleted' : 'Could not delete assignment');
    if (success) Navigator.pop(context);
  }

  Future<void> _addComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) {
      _snack('Write a comment first.', false);
      return;
    }
    setState(() => _addingComment = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res =
        await staff.addAssignmentComment(widget.assignmentId, text);
    if (!mounted) return;
    setState(() => _addingComment = false);
    final ok = res['success'] == true;
    if (ok) {
      _commentCtrl.clear();
      _load();
    }
    _snack(res['message']?.toString(), ok,
        ok ? 'Comment added' : 'Could not add comment');
  }

  Future<void> _deleteComment(int commentId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this comment?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.deleteAssignmentComment(
        widget.assignmentId, commentId);
    if (!mounted) return;
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Comment deleted' : 'Could not delete comment');
    if (success) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getAssignmentDetail(widget.assignmentId);
    if (!mounted) return;
    if (res['success'] == true) {
      final a = res['assignment'] ?? res['data'];
      setState(() {
        _assignment = a is Map ? Map<String, dynamic>.from(a) : {};
        final rawComments = res['comments'] ?? _assignment?['comments'];
        _comments = rawComments is List ? rawComments : [];
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Could not load this assignment.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _assignment ?? {};
    final teacher = a['teacher'] is Map
        ? Map<String, dynamic>.from(a['teacher'] as Map)
        : null;
    final tuition = a['tuition'] is Map
        ? Map<String, dynamic>.from(a['tuition'] as Map)
        : null;
    final status = (a['status'] ?? '').toString();
    // Single comment string only — 'comments' is the LIST below, so it
    // must not be stringified here.
    final comment = (a['comment'] ?? a['remarks'] ?? a['cancel_comment'] ?? '')
        .toString();
    final cancelPending = (a['cancellation_pending'] == true) ||
        status.toLowerCase().contains('cancellation pending') ||
        status.toLowerCase().contains('cancel_pending') ||
        comment.toLowerCase().contains('cancellation pending');
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canEdit = staff.hasPermission('app.assignment_edit');
    final canCall = staff.hasPermission('app.call_guardian');
    final canComment = staff.hasPermission('app.assignment_comment');
    final canRecordings = staff.hasPermission('app.recordings');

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
                          eyebrow: 'Assignment', title: 'Assignment Details'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          children: [
                            _row(Icons.person_outline, 'Teacher',
                                teacher?['name'] ?? a['teacher_name']),
                            _row(Icons.school_outlined, 'Tuition',
                                tuition?['tuition_code'] ?? a['tuition_code']),
                            _row(Icons.menu_book_outlined, 'Subjects',
                                tuition?['prefered_subjects'] ??
                                    tuition?['subjects']),
                            _row(Icons.place_outlined, 'Area',
                                [tuition?['area'], tuition?['city']]
                                    .where((e) => e != null)
                                    .join(', ')),
                            _row(Icons.payments_outlined, 'Salary',
                                tuition?['salary'] != null
                                    ? '৳${tuition!['salary']}'
                                    : null),
                            _row(Icons.info_outline, 'Status',
                                status.isEmpty ? null : status),
                            _row(Icons.schedule_outlined, 'Assigned',
                                a['date'] ?? a['assigned_date']),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Comment', title: 'Staff Comment'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    comment.isEmpty
                                        ? 'No comment on this assignment.'
                                        : comment,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                                // Cancellation Pending badge NEXT TO the
                                // comment — not only in the status cell.
                                if (cancelPending) ...[
                                  const SizedBox(width: 8),
                                  const Pill('Cancellation Pending',
                                      tone: PillTone.warning),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      // ── Edit / Delete (open assignments only) ──
                      if (!_isClosed) ...[
                        const SizedBox(height: AppTheme.gapMd),
                        Row(
                          children: [
                            if (canEdit)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _editing ? null : _editAssignment,
                                icon: const Icon(Icons.edit_outlined,
                                    size: 18),
                                label: const Text('Edit'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 44)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    _deleting ? null : _deleteAssignment,
                                icon: const Icon(Icons.delete_outline,
                                    size: 18),
                                label: const Text('Delete'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  foregroundColor: AppTheme.errorColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      // ── Call teacher / guardian (open assignments
                      // only, M24): masked Issabel bridge — the numbers
                      // are resolved server-side and shown masked here.
                      if (!_isClosed) ...[
                        const SizedBox(height: AppTheme.gapMd),
                        Row(
                          children: [
                            if (canCall)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _calling != null
                                      ? null
                                      : () => _callParty('teacher'),
                                icon: const Icon(Icons.call_outlined,
                                    size: 18),
                                label: Text(_calling == 'teacher'
                                    ? 'Calling…'
                                    : 'Call Teacher'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 44)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (canCall)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _calling != null
                                      ? null
                                      : () => _callParty('guardian'),
                                icon: const Icon(Icons.call_outlined,
                                    size: 18),
                                label: Text(_calling == 'guardian'
                                    ? 'Calling…'
                                    : 'Call Guardian'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 44)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Teacher: ${maskPhone(teacher?['phone'] ?? teacher?['phone_number'])}'
                          '  •  Guardian: ${maskPhone(tuition?['gurdian_number'] ?? tuition?['guardian_number'])}'
                          ' — numbers are hidden, the call goes through Issabel.',
                          style: const TextStyle(
                              color: AppTheme.slate, fontSize: 12),
                        ),
                        // ── Web Call guardian (direct browser call, no
                        // mobile leg): the staff member's browser is the
                        // phone. The bridge buttons above are unchanged.
                        if (canCall) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _webCallGuardian,
                              icon: const Icon(Icons.phone_in_talk_outlined,
                                  size: 18),
                              label: const Text('Web Call Guardian'),
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 44)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Web Call rings your browser directly — no mobile leg, no extra trunk charge. The guardian\'s number stays private.',
                            style: TextStyle(
                                color: AppTheme.slate, fontSize: 12),
                          ),
                          // ── Tasks 6 + 10: WhatsApp from the official
                          // number — send the tutor's CV to the guardian,
                          // read the guardian's replies, message the tutor.
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _sendingCv ? null : _sendCv,
                                  icon: const Icon(Icons.send_outlined,
                                      size: 18),
                                  label: Text(_sendingCv
                                      ? 'পাঠানো হচ্ছে…'
                                      : 'CV পাঠান'),
                                  style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(0, 44)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _chatLoading ? null : _showGuardianChat,
                                  icon: const Icon(Icons.chat_outlined,
                                      size: 18),
                                  label: Text(_chatLoading
                                      ? 'লোড হচ্ছে…'
                                      : 'Guardian Chat'),
                                  style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 44)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _whatsappTutor,
                              icon: const Icon(Icons.message_outlined,
                                  size: 18),
                              label: const Text('WhatsApp Tutor'),
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'CV / মেসেজ অফিসিয়াল WhatsApp নম্বর থেকে যায় — অভিভাবক বা টিউটরের নম্বর কখনো দেখা যায় না।',
                            style: TextStyle(
                                color: AppTheme.slate, fontSize: 12),
                          ),
                        ],
                      ],
                      // ── Recordings (M23): calls about this assignment,
                      // with a signed recording URL when the PBX has one.
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Recordings', title: 'Call Recordings'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (_recordingsLoading)
                        const PremiumCard(
                          child: Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        )
                      else if (_recordingsError != null)
                        PremiumCard(
                          child: Text(_recordingsError!,
                              style: const TextStyle(
                                  color: AppTheme.slate, fontSize: 13)),
                        )
                      else if (_recordings.isEmpty)
                        const PremiumCard(
                          child: Text(
                            'Kono recording nei. Call korle ekhane recording dekhabe.',
                            style: TextStyle(
                                color: AppTheme.slate, fontSize: 13),
                          ),
                        )
                      else
                        ..._recordings.map((r) {
                          final rm = r as Map<String, dynamic>? ?? {};
                          final who = (rm['caller_name'] ??
                                  rm['teacher_name'] ??
                                  rm['guardian_name'] ??
                                  rm['gurdian_name'] ??
                                  'Call')
                              .toString();
                          final when =
                              (rm['call_time'] ?? rm['created_at'] ?? '')
                                  .toString();
                          final rec = (rm['recording_url'] ?? '').toString();
                          final st = (rm['status'] ?? '').toString();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: PremiumCard(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(who,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14)),
                                        if (when.isNotEmpty)
                                          Text(
                                            when.substring(
                                                0,
                                                when.length > 16
                                                    ? 16
                                                    : when.length),
                                            style: const TextStyle(
                                                color: AppTheme.slate,
                                                fontSize: 12),
                                          ),
                                        if (st.isNotEmpty)
                                          Text(st,
                                              style: const TextStyle(
                                                  color: AppTheme.slate,
                                                  fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  if (canRecordings)
                                    OutlinedButton.icon(
                                      onPressed: rec.isEmpty
                                          ? null
                                          : () => _openRecording(rec),
                                    icon: const Icon(
                                        Icons.play_circle_outline,
                                        size: 18),
                                    label: Text(rec.isEmpty
                                        ? 'No recording'
                                        : 'Play'),
                                    style: OutlinedButton.styleFrom(
                                        minimumSize:
                                            const Size(0, 40)),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      // ── Comments thread ──
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Comments', title: 'Comments'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (_comments.isEmpty)
                        const PremiumCard(
                          child: Text(
                            'Kono comment nei. Niche likhe add korun.',
                            style: TextStyle(
                                color: AppTheme.slate, fontSize: 13),
                          ),
                        )
                      else
                        ..._comments.map((c) {
                          final cm = c as Map<String, dynamic>? ?? {};
                          final text = (cm['comment'] ?? '').toString();
                          final by =
                              (cm['staff_name'] ?? cm['name'] ?? '').toString();
                          final when = (cm['created_at'] ?? '').toString();
                          final cid = cm['id'];
                          final commentId =
                              cid is int ? cid : int.tryParse('$cid') ?? 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: PremiumCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(text,
                                      style: const TextStyle(fontSize: 14)),
                                  if (by.isNotEmpty || when.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            [
                                              if (by.isNotEmpty) by,
                                              if (when.isNotEmpty)
                                                when.substring(
                                                    0,
                                                    when.length > 16
                                                        ? 16
                                                        : when.length),
                                            ].join(' • '),
                                            style: const TextStyle(
                                                color: AppTheme.slate,
                                                fontSize: 12),
                                          ),
                                        ),
                                        // Delete only on the writer's own
                                        // comments: the backend sends
                                        // is_own per row (same rule it
                                        // enforces on delete). Admins may
                                        // delete any comment.
                                        if (commentId != 0 &&
                                            (cm['is_own'] == true ||
                                                _isAdmin))
                                          IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline,
                                                size: 18),
                                            color: AppTheme.errorColor,
                                            tooltip: 'Delete my comment',
                                            onPressed: () =>
                                                _deleteComment(commentId),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 8),
                      if (canComment) ...[
                        TextField(
                          controller: _commentCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            hintText: 'Add a comment…',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        LoadingButton(
                          label: 'Add Comment',
                          loading: _addingComment,
                          onPressed: _addComment,
                          icon: Icons.comment_outlined,
                        ),
                      ],
                      if (cancelPending) ...[
                        const SizedBox(height: AppTheme.gapMd),
                        Consumer<StaffProvider>(
                          builder: (context, staff, _) {
                            // Admin-only: agents and Call staff never see
                            // these buttons, and the backend returns 403
                            // for them too.
                            if (!staff.isAdmin) {
                              return const Text(
                                'This assignment has a cancellation pending. Only '
                                'an admin can approve the cancellation.',
                                style: TextStyle(
                                    color: AppTheme.slate, fontSize: 12),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'This assignment has a cancellation pending.',
                                  style: TextStyle(
                                      color: AppTheme.slate, fontSize: 12),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: LoadingButton(
                                        label: 'Approve Cancellation',
                                        loading: _deciding,
                                        onPressed: () =>
                                            _decideCancellation(true),
                                        icon: Icons.check_circle_outline,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _deciding
                                            ? null
                                            : () =>
                                                _decideCancellation(false),
                                        icon: const Icon(
                                            Icons.cancel_outlined,
                                            size: 18),
                                        label:
                                            const Text('Reject'),
                                        style: OutlinedButton.styleFrom(
                                            minimumSize:
                                                const Size(0, 48)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }

  /// Admins may delete any assignment comment (the backend allows
  /// manage_admin as well as the comment's author). Own comments are
  /// marked by the backend's per-row `is_own` flag.
  bool get _isAdmin {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    return staff.isAdmin;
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
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
