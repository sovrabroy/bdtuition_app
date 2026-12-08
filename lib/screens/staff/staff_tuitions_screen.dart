import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../chat/chat_screen.dart';
import 'staff_lead_detail_screen.dart';
import 'staff_tuition_form_screen.dart';

/// Staff tuitions list: all recent tuitions from the live staff API.
/// Tap a tuition to open its details; the pencil opens the edit form,
/// and "New Tuition" creates one (always as a New lead).
///
/// M5/M6 — long-press a card to start multi-select, then bulk-delete
/// or bulk-set the status (Available / Pending / Processing only —
/// Booked is auto on assignment, Cancelled only on admin approval).
/// M7 — "Upload CSV" imports tuitions from a .csv in the website's
/// column order. M9 — the phone button calls the guardian through
/// the Issabel bridge (number stays masked). M11 — a tuition with a
/// pending cancellation shows a badge, and the admin gets Approve /
/// Reset buttons right on the card.
class StaffTuitionsScreen extends StatefulWidget {
  const StaffTuitionsScreen({super.key});

  @override
  State<StaffTuitionsScreen> createState() => _StaffTuitionsScreenState();
}

class _StaffTuitionsScreenState extends State<StaffTuitionsScreen> {
  final Set<int> _selected = {};
  bool _busy = false;

  // Search + status filter — ported from the old Call Leads tab, which
  // showed this same Manage tuitions list and was removed as a
  // duplicate. The /staff/tuitions endpoint takes no filter params,
  // so the list is filtered locally (code / guardian / area / city).
  final _searchCtrl = TextEditingController();
  String _status = '';
  String _query = '';

  static const _filters = [
    ('', 'All'),
    ('new', 'New'),
    ('contacted', 'Contacted'),
    ('available', 'Available'),
    ('pending', 'Pending'),
    ('booked', 'Booked'),
    ('cancelled', 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadTuitions();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// The tuitions list after the search + status filter.
  List<dynamic> _visible(List<dynamic> all) {
    return all.where((item) {
      final m = item as Map<String, dynamic>? ?? {};
      if (_status.isNotEmpty &&
          (m['status'] ?? '').toString().toLowerCase() !=
              _status.toLowerCase()) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final haystack = [
        m['tuition_code'],
        m['code'],
        m['gurdian_name'],
        m['guardian_name'],
        m['area'],
        m['city'],
        m['class'],
      ].where((e) => e != null).map((e) => e.toString().toLowerCase()).join(
          ' ');
      return haystack.contains(q);
    }).toList();
  }

  int? _idOf(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final id = m['id'];
    if (id is int) return id;
    return int.tryParse('$id');
  }

  bool _isPendingCancellation(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    return (m['explanation_approval'] ?? '').toString().toLowerCase() ==
        'pending';
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openForm([Map<String, dynamic>? tuition]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StaffTuitionFormScreen(tuition: tuition),
      ),
    );
    if (saved == true && mounted) {
      Provider.of<StaffProvider>(context, listen: false).loadTuitions();
    }
  }

  Future<void> _callGuardian(int id) async {
    setState(() => _busy = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .callLead(id);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack((res['message'] ?? (res['success'] == true
            ? 'Calling — your phone will ring first.'
            : 'Could not start the call'))
        .toString());
  }

  Future<void> _deleteOne(int id, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete tuition?'),
        content: Text('Delete $label? This cannot be undone.'),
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
    if (ok != true) return;
    setState(() => _busy = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .deleteTuition(id);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack((res['message'] ?? 'Could not delete the tuition').toString());
  }

  Future<void> _bulkDelete() async {
    if (_selected.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete tuitions?'),
        content: Text(
            'Delete ${_selected.length} selected tuition(s)? This cannot be undone.'),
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
    if (ok != true) return;
    setState(() => _busy = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .bulkDeleteTuitions(_selected.toList());
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res['success'] == true) _selected.clear();
    });
    _snack((res['message'] ?? 'Could not delete').toString());
  }

  Future<void> _bulkStatus(String status) async {
    if (_selected.isEmpty) return;
    setState(() => _busy = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .bulkUpdateTuitionStatus(_selected.toList(), status);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res['success'] == true) _selected.clear();
    });
    _snack((res['message'] ?? 'Could not update').toString());
  }

  Future<void> _uploadCsv() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
    );
    final file = picked?.files.single;
    if (file == null || file.path == null) {
      if (file != null) _snack('Could not read that file from the phone.');
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .uploadTuitionsCsv(file.path!, file.name);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack((res['message'] ?? 'Upload failed').toString());
  }

  Future<void> _decideCancellation(int id, bool approve) async {
    setState(() => _busy = true);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = approve
        ? await staff.approveTuitionCancellation(id)
        : await staff.resetTuitionToAvailable(id);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack((res['message'] ?? 'Could not update').toString());
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (context, staff, _) {
        final selecting = _selected.isNotEmpty;
        final canCreate = staff.hasPermission('app.tuition_create');
        final canEdit = staff.hasPermission('app.tuition_edit');
        final canDelete = staff.hasPermission('app.tuition_delete');
        final visible = _visible(staff.tuitions);
        return Column(
          children: [
            if (canCreate)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add_outlined, size: 19),
                      label: const Text('New Tuition'),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 46)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _uploadCsv,
                    icon: const Icon(Icons.upload_file_outlined, size: 19),
                    label: const Text('Upload CSV'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by guardian, area or code',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
                ),
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: _filters.map((f) {
                  final selected = _status == f.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.$2),
                      selected: selected,
                      selectedColor: AppTheme.sageSoft,
                      onSelected: (_) => setState(() => _status = f.$1),
                    ),
                  );
                }).toList(),
              ),
            ),
            if (selecting && (canEdit || canDelete))
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.sageSoft,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                ),
                child: Row(
                  children: [
                    Text('${_selected.length} selected',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(_selected.clear),
                      child: const Text('Clear'),
                    ),
                    if (canEdit)
                      PopupMenuButton<String>(
                        tooltip: 'Set status',
                      onSelected: _bulkStatus,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'Available', child: Text('Available')),
                        PopupMenuItem(
                            value: 'Pending', child: Text('Pending')),
                        PopupMenuItem(
                            value: 'Processing', child: Text('Processing')),
                      ],
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Set status'),
                          Icon(Icons.arrow_drop_down, size: 18),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (canDelete)
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: AppTheme.errorColor),
                        tooltip: 'Delete selected',
                        onPressed: _busy ? null : _bulkDelete,
                      ),
                  ],
                ),
              ),
            if (selecting && (canEdit || canDelete))
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Text(
                  'Long-press a card to select more. Booked / Cancelled cannot be set by hand.',
                  style: TextStyle(color: AppTheme.slate, fontSize: 12),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: staff.loadTuitions,
                child: staff.tuitionsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : visible.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 48),
                              staff.error != null
                                  ? ErrorStateView(
                                      message: staff.error!,
                                      onRetry: staff.loadTuitions)
                                  : EmptyState(
                                      icon: Icons.school_outlined,
                                      title: 'No tuitions found',
                                      message: (_status.isNotEmpty ||
                                              _query.isNotEmpty)
                                          ? 'No tuitions match this search or filter. Try another one.'
                                          : 'Tuitions will appear here once guardians post them — or create one with New Tuition.',
                                      action: OutlinedButton.icon(
                                        onPressed: staff.loadTuitions,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Refresh'),
                                      ),
                                    ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: visible.length,
                            itemBuilder: (context, i) =>
                                _card(visible[i]),
                          ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canCall = staff.hasPermission('app.call_guardian');
    final canChat = staff.hasPermission('app.chat');
    final canEdit = staff.hasPermission('app.tuition_edit');
    final canDelete = staff.hasPermission('app.tuition_delete');
    final canBulk = canEdit || canDelete;
    final code = (m['tuition_code'] ?? m['code'] ?? '').toString();
    final status = (m['status'] ?? '').toString();
    final id = _idOf(item);
    final pendingCancel = _isPendingCancellation(item);
    final selected = id != null && _selected.contains(id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        // A tuition IS a lead: tapping opens the same View Details
        // (call, approve, assign) as from the Leads tab.
        onTap: id == null
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffLeadDetailScreen(
                      leadId: id,
                      leadTitle: code.isEmpty ? 'Tuition' : code,
                    ),
                  ),
                ),
        onLongPress: id == null || !canBulk
            ? null
            : () => setState(() {
                  selected ? _selected.remove(id) : _selected.add(id);
                }),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_selected.isNotEmpty)
                  Checkbox(
                    value: selected,
                    onChanged: id == null || !canBulk
                        ? null
                        : (v) => setState(() {
                              v == true
                                  ? _selected.add(id)
                                  : _selected.remove(id);
                            }),
                  ),
                Expanded(
                  child: Text(
                    code.isEmpty ? 'Tuition' : code,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                if (pendingCancel)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD6E7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Cancel Pending',
                        style: TextStyle(
                            color: AppTheme.errorColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                if (status.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.sageSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(status,
                        style: const TextStyle(
                            color: AppTheme.forest,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['prefered_subjects'] != null || m['subjects'] != null)
              _row(Icons.menu_book_outlined,
                  'Subjects: ${m['prefered_subjects'] ?? m['subjects']}'),
            if (m['area'] != null || m['city'] != null)
              _row(Icons.place_outlined,
                  [m['area'], m['city']].where((e) => e != null).join(', ')),
            if (m['salary'] != null)
              _row(Icons.payments_outlined, 'Salary ৳${m['salary']}'),
            if (m['gurdian_name'] != null)
              _row(Icons.person_outline, 'Guardian: ${m['gurdian_name']}'),
            const SizedBox(height: 8),
            Row(
              children: [
                if (canCall)
                  IconButton(
                    icon: const Icon(Icons.call_outlined, size: 20),
                    tooltip: 'Call guardian (Issabel — number stays masked)',
                  onPressed: (id == null || _busy)
                      ? null
                      : () => _callGuardian(id),
                ),
                if (canChat)
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline, size: 20),
                    tooltip: 'Message about this tuition',
                  onPressed: id == null
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                tuitionId: id,
                                title: code.isEmpty
                                    ? 'Tuition Chat'
                                    : 'Chat — $code',
                                role: ChatRole.staff,
                              ),
                            ),
                          ),
                ),
                if (canEdit)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: 'Edit tuition',
                    onPressed: () => _openForm(
                        Map<String, dynamic>.from(m)),
                  ),
                if (canDelete)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: 'Delete tuition',
                  onPressed: (id == null || _busy)
                      ? null
                      : () => _deleteOne(
                          id, code.isEmpty ? 'this tuition' : code),
                ),
                const Spacer(),
                if (pendingCancel)
                  Consumer<StaffProvider>(
                    builder: (context, staff, _) {
                      if (!staff.isAdmin) {
                        return const Text(
                          'Waiting for admin decision',
                          style: TextStyle(
                              color: AppTheme.slate, fontSize: 12),
                        );
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _decideCancellation(id!, false),
                            child: const Text('Reset to Available'),
                          ),
                          ElevatedButton(
                            onPressed: _busy
                                ? null
                                : () => _decideCancellation(id!, true),
                            child: const Text('Approve Cancel'),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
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
