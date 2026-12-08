import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';
import 'staff_teacher_detail_screen.dart';

/// Staff teachers list: every teacher the staff member can assign to a
/// tuition. Tap a teacher for details + CV; create / edit / delete
/// from here. Export opens the CSV in a dialog with a copy button —
/// the app has no file-download flow, and the export URL needs the
/// Bearer token, so it is never opened in a browser.
class StaffTeachersScreen extends StatefulWidget {
  const StaffTeachersScreen({super.key});

  @override
  State<StaffTeachersScreen> createState() => _StaffTeachersScreenState();
}

class _StaffTeachersScreenState extends State<StaffTeachersScreen> {
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    });
  }

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  int _asInt(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;

  Future<void> _export() async {
    setState(() => _exporting = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.exportTeachers();
    if (!mounted) return;
    setState(() => _exporting = false);
    if (res['success'] != true) {
      _snack(res['message']?.toString(), false, 'Could not export teachers');
      return;
    }
    final csv = (res['csv'] ?? '').toString();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Teachers Export (CSV)'),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: SingleChildScrollView(
            child: SelectableText(
              csv.isEmpty ? 'No data returned.' : csv,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csv));
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('CSV copied to clipboard.')),
              );
            },
            child: const Text('Copy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// Create / edit form. Fields sent: name, phone, email, university,
  /// department, gender, subjects — the backend accepts name/phone
  /// plus the rest.
  Future<void> _openTeacherForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final ctrls = <String, TextEditingController>{
      'name': TextEditingController(
          text: (existing?['name'] ?? existing?['full_name'] ?? '')
              .toString()),
      'phone': TextEditingController(
          text: (existing?['phone'] ?? existing?['phone_number'] ?? '')
              .toString()),
      'email': TextEditingController(
          text: (existing?['email'] ?? '').toString()),
      'university': TextEditingController(
          text: (existing?['university'] ?? '').toString()),
      'department': TextEditingController(
          text: (existing?['department'] ?? '').toString()),
      'gender': TextEditingController(
          text: (existing?['gender'] ?? '').toString()),
      'subjects': TextEditingController(
          text: (existing?['subjects'] ??
                      existing?['prefered_subjects'] ??
                      '')
                  .toString()),
    };
    const labels = {
      'name': 'Name',
      'phone': 'Phone',
      'email': 'Email',
      'university': 'University',
      'department': 'Department',
      'gender': 'Gender',
      'subjects': 'Subjects',
    };
    var saving = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => AlertDialog(
          title: Text(isEdit ? 'Edit Teacher' : 'Add Teacher'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: labels.entries.map((e) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: ctrls[e.key],
                    keyboardType: e.key == 'phone'
                        ? TextInputType.phone
                        : TextInputType.text,
                    decoration: InputDecoration(
                      labelText: e.value +
                          (e.key == 'name' ? ' *' : ''),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (ctrls['name']!.text.trim().isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                              content: Text('Name is required.')),
                        );
                        return;
                      }
                      setSheet(() => saving = true);
                      final staff = Provider.of<StaffProvider>(context,
                          listen: false);
                      final data = <String, dynamic>{
                        for (final e in ctrls.entries)
                          if (e.value.text.trim().isNotEmpty)
                            e.key: e.value.text.trim(),
                      };
                      final res = isEdit
                          ? await staff.updateTeacher(
                              _asInt(existing['id']), data)
                          : await staff.createTeacher(data);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx, res['success'] == true);
                      if (mounted) {
                        _snack(
                            res['message']?.toString(),
                            res['success'] == true,
                            res['success'] == true
                                ? (isEdit
                                    ? 'Teacher updated'
                                    : 'Teacher created')
                                : 'Could not save teacher');
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    }
  }

  Future<void> _deleteTeacher(Map<String, dynamic> teacher) async {
    final name = (teacher['name'] ?? 'this teacher').toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete teacher?'),
        content: Text('Delete "$name"? This cannot be undone.'),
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
    final res = await staff.deleteTeacher(_asInt(teacher['id']));
    if (!mounted) return;
    // 422 (teacher has active assignments) surfaces the backend
    // message as-is.
    _snack(res['message']?.toString(), res['success'] == true,
        res['success'] == true
            ? 'Teacher deleted'
            : 'Could not delete teacher');
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context);
    final canCreate = staff.hasPermission('app.teacher_create');
    final canExport = staff.hasPermission('app.teacher_export');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teachers'),
        actions: [
          if (canExport)
            IconButton(
              icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download_outlined),
            tooltip: 'Export CSV',
            onPressed: _exporting ? null : _export,
          ),
          if (canCreate)
            IconButton(
              icon: const Icon(Icons.person_add_outlined),
              tooltip: 'Add Teacher',
              onPressed: () => _openTeacherForm(),
            ),
        ],
      ),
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
                                      'Teachers will appear here once they register — or add one with the + button above.',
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
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canChat = staff.hasPermission('app.chat');
    final canEdit = staff.hasPermission('app.teacher_edit');
    final canDelete = staff.hasPermission('app.teacher_delete');
    final name = (m['name'] ?? m['full_name'] ?? m['teacher_name'] ?? 'Teacher')
        .toString();
    final code = (m['teacher_code'] ?? m['code'] ?? '').toString();
    final phone = (m['phone'] ?? m['phone_number'] ?? '').toString();
    final id = _asInt(m['id']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        onTap: id == 0
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffTeacherDetailScreen(
                        teacherId: id, title: name),
                  ),
                ).then((_) {
                  if (mounted) {
                    Provider.of<StaffProvider>(context, listen: false)
                        .loadTeachers();
                  }
                }),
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
                // Per-teacher chat (M16): the per-tuition ChatScreen
                // thread of the teacher's latest assignment. No
                // assignment yet => no thread to open, button disabled.
                if (canChat)
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline, size: 20),
                    tooltip: _asInt(m['tuition_id']) == 0
                      ? 'No tuition assigned yet'
                      : 'Message about this teacher\u2019s tuition',
                  onPressed: _asInt(m['tuition_id']) == 0
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                tuitionId: _asInt(m['tuition_id']),
                                title: code.isEmpty
                                    ? 'Chat with $name'
                                    : 'Chat — $code',
                                role: ChatRole.staff,
                              ),
                            ),
                          ),
                ),
                if (canEdit)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: 'Edit',
                    onPressed: () => _openTeacherForm(existing: m),
                  ),
                if (canDelete)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: AppTheme.errorColor,
                    tooltip: 'Delete',
                    onPressed: () => _deleteTeacher(m),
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
