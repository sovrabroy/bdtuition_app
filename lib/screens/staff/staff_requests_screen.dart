import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Requests queue: tutor requests + guardian-number requests, with a
/// kind filter and a status filter. Approve / reject per row (pending
/// only). If the server says guardian-number requests are not
/// available yet, that is shown honestly instead of an empty list.
class StaffRequestsScreen extends StatefulWidget {
  const StaffRequestsScreen({super.key});

  @override
  State<StaffRequestsScreen> createState() => _StaffRequestsScreenState();
}

class _StaffRequestsScreenState extends State<StaffRequestsScreen> {
  String _kind = '';
  String _status = '';

  static const _statuses = ['', 'pending', 'processing', 'approved', 'rejected', 'done'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadRequests();
    });
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false).loadRequests(
      kind: _kind.isEmpty ? null : _kind,
      status: _status.isEmpty ? null : _status,
    );
  }

  Future<void> _act(Future<Map<String, dynamic>> Function() call,
      String fallback) async {
    final res = await call();
    if (!mounted) return;
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text(res['message']?.toString() ?? (ok ? 'Done' : fallback)),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _delete(String requestId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete request?'),
        content: Text('Delete the request from "$name"? This cannot be undone.'),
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
    await _act(
        () => staff.deleteRequest(requestId,
            kind: _kind.isEmpty ? null : _kind,
            status: _status.isEmpty ? null : _status),
        'Could not delete the request');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Requests')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    _kindChip('', 'All'),
                    const SizedBox(width: 6),
                    _kindChip('tutor', 'Tutor Requests'),
                    const SizedBox(width: 6),
                    _kindChip('guardian_number', 'Guardian Number'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: _statuses
                      .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s.isEmpty
                              ? 'All Status'
                              : s[0].toUpperCase() + s.substring(1))))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _status = v ?? '');
                    _reload();
                  },
                ),
              ),
              if (_kind == 'guardian_number' &&
                  staff.guardianNumberRequestsAvailable == false)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    'Guardian-number requests are not available on the server yet — '
                    'the backend has no guardian-number request table. Tutor requests below still work.',
                    style: TextStyle(color: AppTheme.slate, fontSize: 12),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: staff.requestsLoading
                      ? const Center(child: CircularProgressIndicator())
                      : staff.requests.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 48),
                                staff.error != null
                                    ? ErrorStateView(
                                        message: staff.error!,
                                        onRetry: _reload)
                                    : EmptyState(
                                        icon: Icons.inbox_outlined,
                                        title: 'Kono request nei',
                                        message:
                                            'Kono request nei. Notun request ashle ekhane dekhabe.',
                                        action: OutlinedButton.icon(
                                          onPressed: _reload,
                                          icon: const Icon(Icons.refresh),
                                          label: const Text('Refresh'),
                                        ),
                                      ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: staff.requests.length,
                              itemBuilder: (context, i) =>
                                  _card(staff.requests[i]),
                            ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _kindChip(String value, String label) {
    final selected = _kind == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.sageSoft,
      onSelected: (_) {
        setState(() => _kind = value);
        _reload();
      },
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final name =
        (m['guardian_name'] ?? m['name'] ?? 'Request').toString();
    final kind = (m['kind'] ?? '').toString();
    final status = (m['status'] ?? '').toString();
    final date = (m['created_at'] ?? '').toString();
    // The backend returns a composite id ('tutor:12' /
    // 'guardian_number:12'); it must be passed back verbatim — a plain
    // int would route a guardian-number decision to the tutor table
    // (and int.tryParse('tutor:12') is null, which used to hide the
    // Approve/Reject buttons entirely). Fall back to kind:request_id.
    final rawId = (m['id'] ?? '').toString();
    final requestKind = kind.isNotEmpty ? kind : 'tutor';
    final requestId = rawId.isNotEmpty
        ? rawId
        : (m['request_id'] != null ? '$requestKind:${m['request_id']}' : '');
    final isPending = status.toLowerCase() == 'pending';
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final canAct = staff.hasPermission(requestKind == 'guardian_number'
        ? 'app.guardian_requests'
        : 'app.tutor_requests');
    final canDelete =
        requestId.isNotEmpty && ['pending', 'rejected'].contains(status.toLowerCase());
    final phone = (m['phone'] ??
            m['guardian_phone'] ??
            m['gurdian_number'] ??
            m['guardian_number'] ??
            '')
        .toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                if (status.isNotEmpty)
                  Pill(status,
                      tone: status.toLowerCase().contains('pending')
                          ? PillTone.warning
                          : PillTone.sage),
                if (canDelete && canAct)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: AppTheme.errorColor,
                    tooltip: 'Delete request',
                    onPressed: () => _delete(requestId, name),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (kind.isNotEmpty)
              _row(Icons.category_outlined,
                  'Kind: ${kind == 'guardian_number' ? 'Guardian Number' : 'Tutor'}'),
            if (phone.isNotEmpty)
              _row(Icons.phone_outlined, maskPhone(phone)),
            if (m['subject'] != null)
              _row(Icons.menu_book_outlined, 'Subject: ${m['subject']}'),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['area'] != null)
              _row(Icons.place_outlined, 'Area: ${m['area']}'),
            if (date.isNotEmpty)
              _row(Icons.schedule_outlined,
                  date.substring(0, date.length > 10 ? 10 : date.length)),
            if (canAct && isPending && requestId.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final staff = Provider.of<StaffProvider>(context,
                            listen: false);
                        _act(
                            () => staff.approveRequest(requestId,
                                kind: _kind.isEmpty ? null : _kind,
                                status:
                                    _status.isEmpty ? null : _status),
                            'Could not approve the request');
                      },
                      icon:
                          const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Approve'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final staff = Provider.of<StaffProvider>(context,
                            listen: false);
                        _act(
                            () => staff.rejectRequest(requestId,
                                kind: _kind.isEmpty ? null : _kind,
                                status:
                                    _status.isEmpty ? null : _status),
                            'Could not reject the request');
                      },
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44)),
                    ),
                  ),
                ],
              ),
            ],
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
