import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// My Tuition — the Call panel's per-staff list
/// (call.bdtuition.com/staff "My Tuition", reproduced in the app).
///
/// Admin assigns tuitions to a staff member -> they appear here for
/// THAT staff member only. The flow is enforced in this order:
///
///   1. **Call Now** (Issabel bridge, guardian number masked) — flips
///      `has_called`.
///   2. **Approve** — DISABLED with the hint "Call first" until
///      `has_called` is true.
///   3. **Assign Teacher** — DISABLED with the hint "Approve first"
///      until `approved` is true.
///
/// The backend enforces the same order with 422s; a backend failure
/// message is shown as-is. Staff never set Booked/Cancelled by hand —
/// neither status is offered anywhere here.
class StaffMyTuitionScreen extends StatefulWidget {
  const StaffMyTuitionScreen({super.key});

  @override
  State<StaffMyTuitionScreen> createState() => _StaffMyTuitionScreenState();
}

class _StaffMyTuitionScreenState extends State<StaffMyTuitionScreen> {
  final _searchCtrl = TextEditingController();
  final _folderCtrl = TextEditingController();
  String _status = '';
  String _folder = 'all';
  bool _addingFolder = false;

  static const _statuses = [
    '',
    'New',
    'Called',
    'Interested',
    'Follow Up',
    'Not Interested',
    'Converted',
    'Transferred',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false)
          .loadMyTuitions(folder: 'all');
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _folderCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload({int page = 1}) async {
    await Provider.of<StaffProvider>(context, listen: false).loadMyTuitions(
      search: _searchCtrl.text.trim(),
      status: _status,
      folder: _folder,
      page: page,
    );
  }

  Future<void> _addFolder() async {
    final name = _folderCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _addingFolder = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.addMyTuitionFolder(name);
    if (!mounted) return;
    setState(() => _addingFolder = false);
    final ok = res['success'] == true;
    if (ok) _folderCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Folder created' : 'Could not create folder')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _deleteFolder(int id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete folder?'),
        content: Text(
            'Delete "$name"? Tuitions inside it will go back to "Folder chhara".'),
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
    final res = await staff.deleteMyTuitionFolder(id);
    if (!mounted) return;
    if (_folder == '$id') setState(() => _folder = 'all');
    final success = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (success ? 'Folder deleted' : 'Could not delete folder')),
        backgroundColor:
            success ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by serial, name, class or area',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchCtrl.clear();
                      _reload();
                    },
                  ),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _reload(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'All Status'),
                items: _statuses
                    .map((s) => DropdownMenuItem(
                        value: s,
                        child: Text(s.isEmpty ? 'All Status' : s)))
                    .toList(),
                onChanged: (v) {
                  setState(() => _status = v ?? '');
                  _reload();
                },
              ),
            ),
            // Folder filter row: All (n) / Folder chhara (n) / each folder
            // (n) + delete, plus a create-folder field.
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                children: [
                  _folderChip('all', 'All (${staff.myTuitionTotalAll})'),
                  _folderChip(
                      '0', 'Folder chhara (${staff.myTuitionNoFolder})'),
                  ...staff.myTuitionFolders.map((f) {
                    final m = f as Map<String, dynamic>? ?? {};
                    final id = m['id'];
                    final fid = id is int ? id : int.tryParse('$id') ?? 0;
                    final name = (m['name'] ?? 'Folder').toString();
                    final cnt = m['cnt'] ?? m['count'] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('$name ($cnt)'),
                            const SizedBox(width: 2),
                            InkWell(
                              onTap: staff.hasPermission('app.my_tuition')
                                  ? () => _deleteFolder(fid, name)
                                  : null,
                              child: const Icon(Icons.close, size: 15),
                            ),
                          ],
                        ),
                        selected: _folder == '$fid',
                        selectedColor: AppTheme.sageSoft,
                        onSelected: (_) {
                          setState(() => _folder = '$fid');
                          _reload();
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
            if (staff.hasPermission('app.my_tuition'))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _folderCtrl,
                      decoration: const InputDecoration(
                        hintText: 'New folder name',
                        isDense: true,
                      ),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addFolder(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _addingFolder ? null : _addFolder,
                    icon: const Icon(Icons.create_new_folder_outlined,
                        size: 18),
                    label: const Text('Folder create'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _reload(page: staff.myTuitionPage),
                child: staff.myTuitionsLoading && staff.myTuitions.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : staff.myTuitions.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 48),
                              if (staff.error != null)
                                ErrorStateView(
                                    message: staff.error!,
                                    onRetry: () => _reload())
                              else if (staff.myTuitionLinked == false)
                                const EmptyState(
                                  icon: Icons.person_off_outlined,
                                  title: 'No Call staff linked',
                                  message:
                                      'My Tuition is for Call staff — no Call staff account is linked to this login.',
                                )
                              else
                                const EmptyState(
                                  icon: Icons.school_outlined,
                                  title: 'Kono tuition nei',
                                  message:
                                      'Kono tuition nei. Admin transfer korle ekhane ashbe.',
                                ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            itemCount: staff.myTuitions.length,
                            itemBuilder: (context, i) => _MyTuitionCard(
                              tuition: staff.myTuitions[i],
                              folders: staff.myTuitionFolders,
                              onChanged: () =>
                                  _reload(page: staff.myTuitionPage),
                            ),
                          ),
              ),
            ),
            if (staff.myTuitions.isNotEmpty) _pagination(staff),
          ],
        );
      },
    );
  }

  Widget _folderChip(String value, String label) {
    final selected = _folder == value;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppTheme.sageSoft,
        onSelected: (_) {
          setState(() => _folder = value);
          _reload();
        },
      ),
    );
  }

  Widget _pagination(StaffProvider staff) {
    final page = staff.myTuitionPage;
    final totalPages = staff.myTuitionTotalPages;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          OutlinedButton(
            onPressed: page > 1 ? () => _reload(page: page - 1) : null,
            child: const Text('‹ Prev'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Page $page of $totalPages  •  ${staff.myTuitionTotal} tuition',
              style:
                  const TextStyle(color: AppTheme.slate, fontSize: 13),
            ),
          ),
          OutlinedButton(
            onPressed:
                page < totalPages ? () => _reload(page: page + 1) : null,
            child: const Text('Next ›'),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// One My Tuition card — fields and buttons in the website's order.
// ─────────────────────────────────────────────────────────────────────────

/// The 7 note colours from the website (white first, then the pastels).
const _noteColors = [
  '#ffffff',
  '#fff3a3',
  '#c8f7c5',
  '#cfe8ff',
  '#ffd6e7',
  '#ffe0b2',
  '#e5e7eb',
];

Color _colorFromHex(String hex) {
  var h = hex.replaceAll('#', '').trim();
  if (h.length == 6) h = 'FF$h';
  return Color(int.tryParse(h, radix: 16) ?? 0xFFFFFFFF);
}

bool _asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  final s = '$v'.toLowerCase();
  return s == '1' || s == 'true' || s == 'yes';
}

int _asInt(dynamic v) {
  if (v is int) return v;
  return int.tryParse('$v') ?? 0;
}

String _shortDate(dynamic v) {
  final s = (v ?? '').toString();
  return s.length >= 10 ? s.substring(0, 10) : s;
}

class _MyTuitionCard extends StatefulWidget {
  final dynamic tuition;
  final List<dynamic> folders;
  final VoidCallback onChanged;

  const _MyTuitionCard({
    required this.tuition,
    required this.folders,
    required this.onChanged,
  });

  @override
  State<_MyTuitionCard> createState() => _MyTuitionCardState();
}

class _MyTuitionCardState extends State<_MyTuitionCard> {
  final _noteCtrl = TextEditingController();
  final _cancelCtrl = TextEditingController();
  String _noteColor = _noteColors[0];
  String? _moveFolderId;
  bool _calling = false;
  bool _savingNote = false;
  bool _moving = false;
  bool _cancelling = false;
  bool _showCancel = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _cancelCtrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _t =>
      widget.tuition as Map<String, dynamic>? ?? {};

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _callNow() async {
    final id = _asInt(_t['id']);
    if (id == 0) return;
    setState(() => _calling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.callMyTuition(id);
    if (!mounted) return;
    setState(() => _calling = false);
    final ok = res['success'] == true;
    _snack(
        res['message']?.toString(),
        ok,
        ok
            ? 'Connecting… your phone will ring in a few seconds.'
            : 'Could not start the call');
    if (ok) widget.onChanged();
  }

  Future<void> _addNote() async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      _snack('Write a note first.', false);
      return;
    }
    final id = _asInt(_t['id']);
    setState(() => _savingNote = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res =
        await staff.addMyTuitionNote(id, note, color: _noteColor);
    if (!mounted) return;
    setState(() => _savingNote = false);
    final ok = res['success'] == true;
    if (ok) {
      _noteCtrl.clear();
      widget.onChanged();
    }
    _snack(res['message']?.toString(), ok,
        ok ? 'Note added' : 'Could not add note');
  }

  Future<void> _move() async {
    final id = _asInt(_t['id']);
    final folderId = int.tryParse(_moveFolderId ?? '') ?? 0;
    setState(() => _moving = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.moveMyTuition(id, folderId);
    if (!mounted) return;
    setState(() => _moving = false);
    final ok = res['success'] == true;
    if (ok) widget.onChanged();
    _snack(res['message']?.toString(), ok,
        ok ? 'Moved' : 'Could not move');
  }

  Future<void> _cancelRequest() async {
    final reason = _cancelCtrl.text.trim();
    if (reason.isEmpty) {
      _snack('Write a cancel reason first.', false);
      return;
    }
    final id = _asInt(_t['id']);
    setState(() => _cancelling = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.cancelRequestMyTuition(id, reason);
    if (!mounted) return;
    setState(() => _cancelling = false);
    final ok = res['success'] == true;
    if (ok) {
      _cancelCtrl.clear();
      setState(() => _showCancel = false);
      widget.onChanged();
    }
    _snack(res['message']?.toString(), ok,
        ok ? 'Cancel request sent to admin' : 'Could not send request');
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canCall = staff.hasPermission('app.call_guardian');
    final canManage = staff.hasPermission('app.my_tuition');
    final t = _t;
    final serial = (t['serial_no'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    final cancelStatus = (t['cancel_status'] ?? '').toString().toLowerCase();
    final cancelPending = cancelStatus == 'pending';
    final isCancelled = status.toLowerCase() == 'cancelled';
    final hasCalled = _asBool(t['has_called']);
    final approved = _asBool(t['approved']);
    final guardian = (t['guardian_name'] ?? t['name'] ?? '').toString();
    final phone = (t['phone'] ?? '').toString();
    final notes = (t['notes'] as List?) ?? [];
    final folderId = t['folder_id'];
    final folderValue = folderId == null ? '0' : '$folderId';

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
                    serial.isEmpty ? 'Tuition' : '#$serial',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                if (status.isNotEmpty) _statusChip(status),
                if (cancelPending) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.warningColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Cancel Pending',
                        style: TextStyle(
                            color: AppTheme.warningColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            if (t['created_at'] != null)
              _row(Icons.schedule_outlined, _shortDate(t['created_at'])),
            if (guardian.isNotEmpty)
              _row(Icons.person_outline, 'Guardian: $guardian'),
            // Guardian phone is MASKED only — never the real number, and
            // there is deliberately NO copy button for it.
            if (phone.isNotEmpty)
              _row(Icons.phone_outlined,
                  '${maskPhone(phone)} — Hidden, call via Issabel'),
            _row(Icons.grade_outlined, 'Class: ${t['class'] ?? '—'}'),
            _row(Icons.place_outlined,
                'Location: ${t['area'] ?? t['location'] ?? '—'}'),
            _row(Icons.school_outlined, 'Medium: ${t['medium'] ?? '—'}'),
            _row(Icons.menu_book_outlined, 'Subject: ${t['subject'] ?? '—'}'),
            _row(Icons.calendar_today_outlined, 'Day: ${t['days'] ?? '—'}'),
            _row(Icons.access_time_outlined, 'Time: ${t['time'] ?? '—'}'),
            _row(Icons.timelapse_outlined,
                'Duration: ${t['duration'] ?? '—'}'),
            _row(Icons.person_outline, 'Gender: ${t['gender'] ?? '—'}'),
            if ((t['requirement'] ?? '').toString().isNotEmpty)
              _row(Icons.list_alt_outlined,
                  'Requirement: ${t['requirement']}'),
            _row(Icons.payments_outlined,
                'Salary: ${t['salary'] == null ? '—' : '৳${t['salary']}'}'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Chip(
                  label: Text(hasCalled ? 'Called ✓' : 'Not called yet'),
                  backgroundColor: hasCalled
                      ? AppTheme.successColor.withValues(alpha: 0.12)
                      : AppTheme.warningColor.withValues(alpha: 0.12),
                ),
                Chip(
                  label: Text(approved ? 'Approved ✓' : 'Not approved'),
                  backgroundColor: approved
                      ? AppTheme.successColor.withValues(alpha: 0.12)
                      : AppTheme.sageSoft,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Buttons in website order: Call Now, Status, View Details,
            // Edit, Cancel Request.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canCall)
                  ElevatedButton.icon(
                    onPressed: _calling ? null : _callNow,
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: Text(_calling ? 'Calling…' : 'Call Now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successColor,
                    foregroundColor: Colors.white,
                  ),
                ),
                if (canManage)
                  OutlinedButton.icon(
                    onPressed: () => _openStatusSheet(context),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: const Text('Status'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StaffMyTuitionDetailScreen(
                          tuitionId: _asInt(t['id']),
                          title: serial.isEmpty ? 'Tuition' : '#$serial',
                        ),
                      ),
                    ).then((_) => widget.onChanged());
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View Details'),
                ),
                if (canManage)
                  OutlinedButton.icon(
                    onPressed: () => _openEditSheet(context),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                if (canManage && !cancelPending && !isCancelled)
                  OutlinedButton.icon(
                    onPressed: () =>
                        setState(() => _showCancel = !_showCancel),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Cancel Request'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorColor,
                    ),
                  ),
              ],
            ),
            if (canManage && _showCancel) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _cancelCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Cancel reason',
                  hintText: 'Why should the admin cancel this tuition?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              LoadingButton(
                label: 'Send Cancel Request',
                loading: _cancelling,
                onPressed: _cancelRequest,
                icon: Icons.send_outlined,
              ),
            ],
            const SizedBox(height: 12),
            const Text('Note',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            Row(
              children: _noteColors.map((hex) {
                final selected = _noteColor == hex;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _noteColor = hex),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: _colorFromHex(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? AppTheme.forest
                              : AppTheme.line,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      child: selected
                          ? const Icon(Icons.check,
                              size: 15, color: AppTheme.forest)
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            if (canManage) ...[
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Add a note…',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              LoadingButton(
                label: 'Add Note',
                loading: _savingNote,
                onPressed: _addNote,
                icon: Icons.note_add_outlined,
              ),
            ],
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              ...notes.take(5).map((n) {
                final m = n as Map<String, dynamic>? ?? {};
                final text = (m['note'] ?? '').toString();
                final color = _colorFromHex(
                    (m['color'] ?? '#ffffff').toString());
                final when = _shortDate(m['created_at']);
                final by = (m['by_name'] ?? '').toString();
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text, style: const TextStyle(fontSize: 13)),
                      if (when.isNotEmpty || by.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            [by, when]
                                .where((e) => e.isNotEmpty)
                                .join(' • '),
                            style: const TextStyle(
                                color: AppTheme.slate, fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            if (canManage)
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: folderValue,
                    decoration:
                        const InputDecoration(labelText: 'Folder', isDense: true),
                    items: [
                      const DropdownMenuItem(
                          value: '0', child: Text('Folder chhara')),
                      ...widget.folders.map((f) {
                        final m = f as Map<String, dynamic>? ?? {};
                        return DropdownMenuItem<String>(
                          value: '${m['id']}',
                          child: Text((m['name'] ?? 'Folder').toString()),
                        );
                      }),
                    ],
                    onChanged: (v) => setState(() => _moveFolderId = v),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _moving ? null : _move,
                  child: const Text('Move'),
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
    if (s == 'new') c = AppTheme.warningColor;
    if (s == 'called') c = AppTheme.sage;
    if (s == 'interested' || s == 'converted') c = AppTheme.successColor;
    if (s.contains('follow')) c = AppTheme.warningColor;
    if (s.contains('not interested')) c = AppTheme.errorColor;
    if (s.contains('transfer')) c = AppTheme.forest;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(
              color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _row(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: AppTheme.sage),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  void _openStatusSheet(BuildContext context) {
    final t = _t;
    var selected = (t['status'] ?? 'New').toString();
    const statuses = [
      'New',
      'Called',
      'Interested',
      'Follow Up',
      'Not Interested',
      'Converted',
      'Transferred',
    ];
    if (!statuses.contains(selected)) selected = 'New';
    final noteCtrl = TextEditingController();
    var saving = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Update Status',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Booked and Cancelled are not offered here — Booked is set when a teacher is assigned, Cancelled only on admin approval.',
                style: TextStyle(color: AppTheme.slate, fontSize: 12),
              ),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: selected,
                onChanged: (v) => setSheet(() => selected = v ?? selected),
                child: Column(
                  children: statuses
                      .map((s) => ListTile(
                            title: Text(s),
                            leading: Radio<String>(value: s),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            onTap: () => setSheet(() => selected = s),
                          ))
                      .toList(),
                ),
              ),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              LoadingButton(
                label: 'Save Status',
                loading: saving,
                onPressed: () async {
                  setSheet(() => saving = true);
                  final staff =
                      Provider.of<StaffProvider>(context, listen: false);
                  final res = await staff.updateMyTuitionStatus(
                    _asInt(t['id']),
                    selected,
                    note: noteCtrl.text.trim().isEmpty
                        ? null
                        : noteCtrl.text.trim(),
                  );
                  if (!context.mounted) return;
                  final ok = res['success'] == true;
                  Navigator.pop(ctx);
                  _snack(res['message']?.toString(), ok,
                      ok ? 'Status updated' : 'Could not update status');
                  if (ok) widget.onChanged();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditSheet(BuildContext context) {
    final t = _t;
    final ctrls = <String, TextEditingController>{
      'class': TextEditingController(text: (t['class'] ?? '').toString()),
      'medium': TextEditingController(text: (t['medium'] ?? '').toString()),
      'subject': TextEditingController(text: (t['subject'] ?? '').toString()),
      'days': TextEditingController(text: (t['days'] ?? '').toString()),
      'time': TextEditingController(text: (t['time'] ?? '').toString()),
      'duration':
          TextEditingController(text: (t['duration'] ?? '').toString()),
      'gender': TextEditingController(text: (t['gender'] ?? '').toString()),
      'requirement':
          TextEditingController(text: (t['requirement'] ?? '').toString()),
      'salary': TextEditingController(text: (t['salary'] ?? '').toString()),
      'area': TextEditingController(text: (t['area'] ?? '').toString()),
    };
    const labels = {
      'class': 'Class',
      'medium': 'Medium',
      'subject': 'Subject',
      'days': 'Day',
      'time': 'Time',
      'duration': 'Duration',
      'gender': 'Gender',
      'requirement': 'Requirement',
      'salary': 'Salary',
      'area': 'Location / Area',
    };
    var saving = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Edit Tuition',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                ...labels.entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: ctrls[e.key],
                        maxLines: e.key == 'requirement' ? 3 : 1,
                        decoration: InputDecoration(
                          labelText: e.value,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    )),
                LoadingButton(
                  label: 'Save Changes',
                  loading: saving,
                  onPressed: () async {
                    setSheet(() => saving = true);
                    final staff =
                        Provider.of<StaffProvider>(context, listen: false);
                    final data = <String, dynamic>{
                      for (final e in ctrls.entries)
                        e.key: e.value.text.trim(),
                    };
                    final res =
                        await staff.updateMyTuition(_asInt(t['id']), data);
                    if (!context.mounted) return;
                    final ok = res['success'] == true;
                    Navigator.pop(ctx);
                    _snack(res['message']?.toString(), ok,
                        ok ? 'Tuition updated' : 'Could not update');
                    if (ok) widget.onChanged();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Detail screen: full field table + Approve + Assign Teacher + history.
// ─────────────────────────────────────────────────────────────────────────

class StaffMyTuitionDetailScreen extends StatefulWidget {
  final int tuitionId;
  final String title;

  const StaffMyTuitionDetailScreen({
    super.key,
    required this.tuitionId,
    required this.title,
  });

  @override
  State<StaffMyTuitionDetailScreen> createState() =>
      _StaffMyTuitionDetailScreenState();
}

class _StaffMyTuitionDetailScreenState
    extends State<StaffMyTuitionDetailScreen> {
  Map<String, dynamic>? _tuition;
  List<dynamic> _notes = [];
  List<dynamic> _assignments = [];
  bool _loading = true;
  String? _error;
  bool _approving = false;
  bool _assigning = false;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTeachers();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.getMyTuitionDetail(widget.tuitionId);
    if (!mounted) return;
    if (res['success'] == true) {
      final t = res['tuition'];
      setState(() {
        _tuition = t is Map ? Map<String, dynamic>.from(t) : {};
        _notes = (res['notes'] as List?) ??
            ((_tuition?['notes']) as List?) ??
            [];
        _assignments = (res['assignments'] as List?) ?? [];
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['message']?.toString() ?? 'Could not load this tuition.';
        _loading = false;
      });
    }
  }

  void _snack(String? message, bool ok, [String fallback = '']) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message ?? fallback),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _approve() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this tuition?'),
        content: const Text(
            'The tuition will be approved so a teacher can be assigned to it.'),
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
    final res = await staff.approveMyTuition(widget.tuitionId);
    if (!mounted) return;
    setState(() => _approving = false);
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Tuition approved' : 'Could not approve');
    if (success) _load();
  }

  Future<void> _openTeacherPicker() async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    if (staff.teachers.isEmpty) await staff.loadTeachers();
    if (!mounted) return;
    final queryCtrl = TextEditingController();
    var query = '';
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final teachers = staff.teachers.where((t) {
            final m = t as Map<String, dynamic>? ?? {};
            final hay = [
              m['name'],
              m['full_name'],
              m['teacher_name'],
              m['teacher_code'],
              m['code'],
              m['university'],
              m['department'],
            ].where((e) => e != null).join(' ').toLowerCase();
            return query.isEmpty || hay.contains(query.toLowerCase());
          }).toList();
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Assign a Teacher',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: queryCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Search teachers by name, code or university',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setSheet(() => query = v.trim()),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: teachers.isEmpty
                        ? const Center(
                            child: Text('No teachers found.',
                                style: TextStyle(color: AppTheme.slate)))
                        : ListView.builder(
                            itemCount: teachers.length,
                            itemBuilder: (ctx, i) {
                              final m = teachers[i]
                                  as Map<String, dynamic>? ?? {};
                              final id = _asInt(m['id']);
                              final name = (m['name'] ??
                                      m['full_name'] ??
                                      m['teacher_name'] ??
                                      'Teacher')
                                  .toString();
                              final code = (m['teacher_code'] ?? m['code'] ?? '')
                                  .toString();
                              return ListTile(
                                leading: const CircleAvatar(
                                  backgroundColor: AppTheme.sageSoft,
                                  child: Icon(Icons.person,
                                      color: AppTheme.forest),
                                ),
                                title: Text(name),
                                subtitle: Text([
                                  if (code.isNotEmpty) 'Code: $code',
                                  if (m['university'] != null)
                                    '${m['university']}',
                                ].join(' • ')),
                                trailing: const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 14),
                                onTap: () => Navigator.pop(ctx, id),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked == null || picked == 0 || !mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign this teacher?'),
        content: const Text(
            'The assignment will be created for this tuition.'),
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
    if (confirm != true || !mounted) return;
    setState(() => _assigning = true);
    final res = await staff.assignTeacherToMyTuition(
        tuitionId: widget.tuitionId, teacherId: picked);
    if (!mounted) return;
    setState(() => _assigning = false);
    final success = res['success'] == true;
    _snack(res['message']?.toString(), success,
        success ? 'Teacher assigned' : 'Could not assign teacher');
    if (success) _load();
  }

  @override
  Widget build(BuildContext context) {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canApprove = staff.hasPermission('app.approve');
    final canAssign = staff.hasPermission('app.assign_teacher');
    final t = _tuition ?? {};
    final hasCalled = _asBool(t['has_called']);
    final approved = _asBool(t['approved']);
    final phone = (t['phone'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    final cancelStatus = (t['cancel_status'] ?? '').toString().toLowerCase();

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
                          eyebrow: 'My Tuition', title: 'Tuition Details'),
                      const SizedBox(height: AppTheme.gapMd),
                      PremiumCard(
                        child: Column(
                          children: [
                            _row(Icons.confirmation_number_outlined, 'Serial',
                                t['serial_no']),
                            _row(Icons.info_outline, 'Status', status),
                            if (cancelStatus.isNotEmpty)
                              _row(Icons.cancel_outlined, 'Cancel Status',
                                  t['cancel_status']),
                            if ((t['cancel_reason'] ?? '')
                                .toString()
                                .isNotEmpty)
                              _row(Icons.comment_outlined, 'Cancel Reason',
                                  t['cancel_reason']),
                            _row(Icons.schedule_outlined, 'Date',
                                _shortDate(t['created_at'])),
                            _row(Icons.grade_outlined, 'Class', t['class']),
                            _row(Icons.place_outlined, 'Location',
                                t['area'] ?? t['location']),
                            _row(Icons.school_outlined, 'Medium', t['medium']),
                            _row(Icons.menu_book_outlined, 'Subject',
                                t['subject']),
                            _row(Icons.calendar_today_outlined, 'Day',
                                t['days']),
                            _row(Icons.access_time_outlined, 'Time', t['time']),
                            _row(Icons.timelapse_outlined, 'Duration',
                                t['duration']),
                            _row(Icons.person_outline, 'Gender', t['gender']),
                            _row(Icons.list_alt_outlined, 'Requirement',
                                t['requirement']),
                            _row(Icons.payments_outlined, 'Salary',
                                t['salary'] == null
                                    ? null
                                    : '৳${t['salary']}'),
                            _row(Icons.person_outline, 'Guardian',
                                t['guardian_name'] ?? t['name']),
                            // Masked only, no copy button — same rule as
                            // every other staff screen.
                            _row(
                                Icons.phone_outlined,
                                'Guardian Phone',
                                phone.isEmpty
                                    ? null
                                    : hiddenPhoneLabel(phone)),
                            if ((t['manage_status'] ?? '')
                                .toString()
                                .isNotEmpty)
                              _row(Icons.info_outline, 'Manage Status',
                                  t['manage_status']),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapXl),
                      if (canApprove || canAssign)
                        const SectionHeader(
                            eyebrow: 'Flow',
                            title: 'Call → Approve → Assign'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (canApprove)
                        LoadingButton(
                          label: 'Approve Tuition',
                          loading: _approving,
                        // Disabled until a call is logged — "Call first".
                        onPressed: hasCalled ? _approve : null,
                        icon: Icons.check_circle_outline,
                      ),
                      if (canApprove && !hasCalled) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Call first — approve unlocks after you call the guardian.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      ] else if (canApprove && approved) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Approved ✓ — a teacher can now be assigned.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (canAssign)
                        LoadingButton(
                          label: 'Assign Teacher',
                          loading: _assigning,
                        // Disabled until approved — "Approve first".
                        onPressed: approved ? _openTeacherPicker : null,
                        icon: Icons.assignment_turned_in_outlined,
                      ),
                      if (canAssign && !approved) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Approve first — assigning unlocks after approval.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'History', title: 'Assignments'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (_assignments.isEmpty)
                        const Text(
                          'No assignments yet for this tuition.',
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 13),
                        )
                      else
                        ..._assignments.take(5).map((a) {
                          final m = a as Map<String, dynamic>? ?? {};
                          final teacher = (m['teacher_name'] ??
                                  m['teacher'] ??
                                  m['name'] ??
                                  'Teacher')
                              .toString();
                          final when = _shortDate(m['created_at']);
                          final aStatus = (m['status'] ?? '').toString();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PremiumCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(teacher,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700)),
                                  if (aStatus.isNotEmpty || when.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        [aStatus, when]
                                            .where((e) => e.isNotEmpty)
                                            .join(' • '),
                                        style: const TextStyle(
                                            color: AppTheme.slate,
                                            fontSize: 12),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: AppTheme.gapXl),
                      const SectionHeader(
                          eyebrow: 'History', title: 'Notes'),
                      const SizedBox(height: AppTheme.gapMd),
                      if (_notes.isEmpty)
                        const Text(
                          'No notes yet for this tuition.',
                          style:
                              TextStyle(color: AppTheme.slate, fontSize: 13),
                        )
                      else
                        ..._notes.take(5).map((n) {
                          final m = n as Map<String, dynamic>? ?? {};
                          final text = (m['note'] ?? '').toString();
                          final color = _colorFromHex(
                              (m['color'] ?? '#ffffff').toString());
                          final when = _shortDate(m['created_at']);
                          final by = (m['by_name'] ?? '').toString();
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(text,
                                    style: const TextStyle(fontSize: 14)),
                                if (when.isNotEmpty || by.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      [by, when]
                                          .where((e) => e.isNotEmpty)
                                          .join(' • '),
                                      style: const TextStyle(
                                          color: AppTheme.slate, fontSize: 11),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }),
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
        ],
      ),
    );
  }
}
