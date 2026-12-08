import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Staff lead detail: full lead info, status change (via the API only),
/// a call-note field, and everything the web panel's View Details has:
///
///  * **Copy buttons** — tuition code and address can be copied, exactly
///    like the tuition view-details link. The guardian phone has NO copy
///    button: staff never see the real number (see below).
///  * **Guardian phone is masked** — shown as `01XXX-XXXXXX — Hidden,
///    call via Issabel`. Staff call through the Issabel bridge only.
///  * **Call Guardian** — masked click-to-call via Issabel: the backend
///    rings the staff member's own phone first and bridges to the guardian.
///  * **Approve Tuition** (web task #5) — approving sets the lead status
///    to Available on the server.
///  * **Assign Teacher** — picking a teacher creates the assignment and
///    the server sets the lead status to Booked automatically.
///  * **Previous call notes** — every note saved against this lead.
///
/// NOTE on status: the dropdown offers only New / Contacted / Available /
/// Pending. Booked is set automatically when a teacher is assigned and
/// Cancelled only on admin cancel approval, so staff cannot set those two
/// by hand — the backend refuses them with a clear message.
class StaffLeadDetailScreen extends StatefulWidget {
  final int leadId;
  final String leadTitle;

  const StaffLeadDetailScreen({
    super.key,
    required this.leadId,
    required this.leadTitle,
  });

  @override
  State<StaffLeadDetailScreen> createState() => _StaffLeadDetailScreenState();
}

class _StaffLeadDetailScreenState extends State<StaffLeadDetailScreen> {
  Map<String, dynamic>? _lead;
  List<dynamic> _callNotes = [];
  bool _loading = true;
  String? _error;
  String _status = 'new';
  final _noteCtrl = TextEditingController();
  bool _savingStatus = false;
  bool _savingNote = false;
  bool _calling = false;
  bool _approving = false;
  bool _assigning = false;
  int? _selectedTeacherId;

  static const _changeableStatuses = ['new', 'contacted', 'available', 'pending'];

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    });
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  /// Pick the first non-empty value among the given keys (the panel uses
  /// several spellings, e.g. `gurdian_name` vs `guardian_name`).
  dynamic _pick(Map<String, dynamic>? m, List<String> keys) {
    if (m == null) return null;
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) return v;
    }
    return null;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getLeadDetail(widget.leadId);
    if (!mounted) return;
    if (res['success'] == true) {
      final lead = res['lead'] ?? res['data'];
      setState(() {
        _lead = lead is Map ? Map<String, dynamic>.from(lead) : {};
        _callNotes = (res['call_notes'] as List?) ?? [];
        _status = (_lead?['status'] ?? 'new').toString().toLowerCase();
        if (!_changeableStatuses.contains(_status)) _status = 'new';
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Could not load this lead.';
        _loading = false;
      });
    }
  }

  void _copy(String label, String? value) {
    if (value == null || value.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied')),
    );
  }

  Future<void> _saveStatus() async {
    setState(() => _savingStatus = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.updateLeadStatus(widget.leadId, _status);
    if (!mounted) return;
    setState(() => _savingStatus = false);
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Status updated' : 'Could not update status')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) _load();
  }

  Future<void> _saveNote() async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a short call note first.')),
      );
      return;
    }
    setState(() => _savingNote = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.saveCallNote(widget.leadId, note);
    if (!mounted) return;
    setState(() => _savingNote = false);
    final ok = res['success'] == true;
    if (ok) {
      _noteCtrl.clear();
      _load();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Call note saved' : 'Could not save the note')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _callGuardian() async {
    setState(() => _calling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.callLead(widget.leadId);
    if (!mounted) return;
    setState(() => _calling = false);
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok
                ? 'Connecting… your phone will ring in a few seconds.'
                : 'Could not start the call')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) _load();
  }

  /// M10 — Manual SMS to the guardian. The number is resolved
  /// server-side and never shown here; until an SMS gateway is
  /// configured the backend answers 503 and the message is shown.
  Future<void> _smsGuardian() async {
    final ctrl = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SMS Guardian'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'Write the message to the guardian…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Send SMS')),
        ],
      ),
    );
    if (message == null || message.isEmpty || !mounted) return;
    setState(() => _calling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.sendManualSms(widget.leadId, message);
    if (!mounted) return;
    setState(() => _calling = false);
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'SMS sent' : 'Could not send the SMS')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _approve() async {    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this tuition?'),
        content: const Text(
            'The tuition will be approved and the lead status will become Available.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _approving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.approveLead(widget.leadId);
    if (!mounted) return;
    setState(() => _approving = false);
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success ? 'Tuition approved' : 'Could not approve')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (success) _load();
  }

  Future<void> _assignTeacher() async {
    if (_selectedTeacherId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a teacher first.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign this teacher?'),
        content: const Text(
            'The assignment will be created and the lead status will become Booked automatically.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Assign')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _assigning = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.assignTeacher(
        tuitionId: widget.leadId, teacherId: _selectedTeacherId!);
    if (!mounted) return;
    setState(() => _assigning = false);
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success
                ? 'Teacher assigned — lead is now Booked'
                : 'Could not assign')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (success) _load();
  }

  @override
  Widget build(BuildContext context) {
    final lead = _lead ?? {};
    final code = (_pick(lead, ['tuition_code', 'code']) ?? '').toString();
    final phone = (_pick(lead, ['gurdian_number', 'guardian_number', 'phone']) ?? '')
        .toString();
    final address = [_pick(lead, ['tuition_address', 'address', 'area']),
            _pick(lead, ['city'])]
        .where((e) => e != null && e.toString().isNotEmpty)
        .join(', ');
    final requirement = _pick(lead, [
      'tutor_requirement',
      'tutor_requirements',
      'other_requirements',
      'requirements',
      'gurdian_requirement',
      'guardian_requirement',
    ]);
    final prefUni = _pick(lead, ['preferred_university', 'prefered_university']);
    final status = (_lead?['status'] ?? 'new').toString();
    final alreadyBooked = status.toLowerCase() == 'booked';
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canCall = staff.hasPermission('app.call_guardian');
    final canApprove = staff.hasPermission('app.approve');
    final canAssign = staff.hasPermission('app.assign_teacher');

    return Scaffold(
      appBar: AppBar(title: Text(widget.leadTitle)),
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
                          eyebrow: 'Lead', title: 'Lead Details'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          children: [
                            _row(Icons.person_outline, 'Guardian',
                                _pick(lead, ['gurdian_name', 'guardian_name'])),
                            _row(Icons.phone_outlined, 'Guardian Phone',
                                phone.isEmpty
                                    ? null
                                    : hiddenPhoneLabel(phone)),
                            _rowWithCopy(Icons.confirmation_number_outlined,
                                'Tuition Code', code.isEmpty ? null : code,
                                onCopy: code.isEmpty
                                    ? null
                                    : () => _copy('Tuition code', code)),
                            _row(Icons.tag_outlined, 'Serial',
                                _pick(lead, ['gurdian_serial', 'serial_no', 'serial'])),
                            _row(Icons.grade_outlined, 'Class', lead['class']),
                            _row(Icons.menu_book_outlined, 'Subjects',
                                _pick(lead, ['prefered_subjects', 'subjects'])),
                            _rowWithCopy(Icons.place_outlined, 'Address',
                                address.isEmpty ? null : address,
                                onCopy: address.isEmpty
                                    ? null
                                    : () => _copy('Address', address)),
                            _row(Icons.payments_outlined, 'Salary',
                                lead['salary'] != null
                                    ? '৳${lead['salary']}'
                                    : null),
                            _row(Icons.school_outlined, 'Medium', lead['medium']),
                            _row(Icons.school_outlined, 'Preferred University',
                                prefUni),
                            _row(Icons.list_alt_outlined,
                                'Guardian Requirement', requirement),
                            _row(Icons.schedule_outlined, 'Created',
                                lead['created_at']),
                            _row(Icons.info_outline, 'Status', status),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapMd),
                      if (canCall)
                        LoadingButton(
                          label: 'Call Guardian',
                          loading: _calling,
                          onPressed: _callGuardian,
                          icon: Icons.call_outlined,
                        ),
                      const SizedBox(height: 8),
                      if (canCall)
                        const Text(
                          'The backend rings your own phone first and bridges '
                          'you to the guardian.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _calling ? null : _smsGuardian,
                        icon: const Icon(Icons.sms_outlined, size: 19),
                        label: const Text('SMS Guardian'),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'The SMS goes to the masked guardian number — it is '
                        'never shown in the app.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.slate, fontSize: 12),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      if (canApprove)
                        const SectionHeader(
                            eyebrow: 'Tuition', title: 'Approve Tuition'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (canApprove)
                        LoadingButton(
                          label: 'Approve Tuition',
                          loading: _approving,
                          onPressed: _approve,
                          icon: Icons.check_circle_outline,
                        ),
                      const SizedBox(height: 8),
                      if (canApprove)
                        const Text(
                          'Approving sets the lead status to Available.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      const SizedBox(height: AppTheme.gapXl),
                      if (canAssign)
                        const SectionHeader(
                            eyebrow: 'Assignment',
                            title: 'Assign a Teacher'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (canAssign)
                        Consumer<StaffProvider>(
                          builder: (context, staff, _) {
                            final teachers = staff.teachers;
                          return DropdownButtonFormField<int>(
                            initialValue: _selectedTeacherId,
                            decoration: const InputDecoration(
                                labelText: 'Pick a teacher'),
                            items: teachers.map((t) {
                              final m = t as Map<String, dynamic>? ?? {};
                              final id = m['id'];
                              final name = (m['name'] ??
                                      m['full_name'] ??
                                      m['teacher_name'] ??
                                      'Teacher')
                                  .toString();
                              return DropdownMenuItem<int>(
                                value: id is int
                                    ? id
                                    : int.tryParse('$id') ?? 0,
                                child: Text(name),
                              );
                            }).toList(),
                            onChanged: (v) =>
                                setState(() => _selectedTeacherId = v),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      if (canAssign)
                        LoadingButton(
                          label: 'Assign Teacher',
                          loading: _assigning,
                          onPressed: alreadyBooked ? null : _assignTeacher,
                          icon: Icons.assignment_turned_in_outlined,
                        ),
                      if (alreadyBooked) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'This lead is already Booked — a teacher has been assigned.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Follow-up', title: 'Update Status'),
                      const SizedBox(height: AppTheme.gapMd),
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(
                            labelText: 'Lead Status'),
                        items: _changeableStatuses
                            .map((s) => DropdownMenuItem(
                                value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _status = v ?? _status),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Booked is set automatically when a teacher is '
                        'assigned; Cancelled only on admin approval.',
                        style:
                            TextStyle(color: AppTheme.slate, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      LoadingButton(
                        label: 'Save Status',
                        loading: _savingStatus,
                        onPressed: _saveStatus,
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'Call', title: 'Call Note'),
                      const SizedBox(height: AppTheme.gapMd),
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'What did the guardian say?',
                          hintText:
                              'e.g. Guardian confirmed, will decide tomorrow; call back at 6pm',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      LoadingButton(
                        label: 'Save Call Note',
                        loading: _savingNote,
                        onPressed: _saveNote,
                        icon: Icons.note_add_outlined,
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'History', title: 'Previous Call Notes'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (_callNotes.isEmpty)
                        const Text(
                          'No call notes saved for this lead yet.',
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 13),
                        )
                      else
                        ..._callNotes.map((n) {
                          final m = n as Map<String, dynamic>? ?? {};
                          final text = (m['note'] ?? '').toString();
                          final when = (m['created_at'] ?? '').toString();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PremiumCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(text,
                                      style: const TextStyle(fontSize: 14)),
                                  if (when.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                        when.substring(
                                            0,
                                            when.length > 16
                                                ? 16
                                                : when.length),
                                        style: const TextStyle(
                                            color: AppTheme.slate,
                                            fontSize: 12)),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }

  Widget _row(IconData icon, String label, dynamic value) {
    return _rowWithCopy(icon, label, value, onCopy: null);
  }

  Widget _rowWithCopy(IconData icon, String label, dynamic value,
      {VoidCallback? onCopy}) {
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
            width: 110,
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
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.copy_outlined,
                    size: 18, color: AppTheme.forest),
              ),
            ),
        ],
      ),
    );
  }
}
