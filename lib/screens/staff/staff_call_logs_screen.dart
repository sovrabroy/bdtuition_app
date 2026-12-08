import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';

/// Staff call logs (M33/M34): the staff member's own calls (from the
/// call panel's call_logs, when the backend can see them), with a
/// recording link when one exists. A call with no recording shows that
/// honestly — recordings live on the call server and are only linked
/// when the backend returns a recording URL.
///
/// Scoping is server-side: an admin sees ALL staff calls
/// (teacher_call_logs, unfiltered by caller), an agent sees only
/// their own rows. Filters — search, date and status — are the same
/// ones the backend applies (?search= / ?date= / ?status=).
class StaffCallLogsScreen extends StatefulWidget {
  const StaffCallLogsScreen({super.key});

  @override
  State<StaffCallLogsScreen> createState() => _StaffCallLogsScreenState();
}

class _StaffCallLogsScreenState extends State<StaffCallLogsScreen> {
  final _searchCtrl = TextEditingController();
  DateTime? _date;
  String _status = '';

  static const _statuses = ['', 'Initiated', 'Failed', 'placed', 'answered'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _dateParam =>
      _date == null ? '' : _date!.toIso8601String().substring(0, 10);

  Future<void> _reload() {
    return Provider.of<StaffProvider>(context, listen: false).loadCallLogs(
      search: _searchCtrl.text.trim().isEmpty
          ? null
          : _searchCtrl.text.trim(),
      date: _dateParam.isEmpty ? null : _dateParam,
      status: _status.isEmpty ? null : _status,
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
    _reload();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Call Logs')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      staff.isAdmin
                          ? 'Admin view — calls from all staff.'
                          : 'Your calls only.',
                      style: const TextStyle(
                          color: AppTheme.slate, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search name / tuition code / serial',
                        prefixIcon: const Icon(Icons.search_outlined),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.clear_outlined),
                          onPressed: () {
                            _searchCtrl.clear();
                            _reload();
                          },
                        ),
                      ),
                      onSubmitted: (_) => _reload(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today_outlined,
                                size: 17),
                            label: Text(_date == null
                                ? 'Pick a date'
                                : _dateParam),
                          ),
                        ),
                        if (_date != null) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.clear_outlined),
                            tooltip: 'Clear date',
                            onPressed: () {
                              setState(() => _date = null);
                              _reload();
                            },
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _status,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                            ),
                            items: _statuses
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                          s.isEmpty ? 'All statuses' : s),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              setState(() => _status = v ?? '');
                              _reload();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: staff.callLogsLoading
                      ? const Center(child: CircularProgressIndicator())
                      : staff.callLogs.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 48),
                                staff.error != null
                                    ? ErrorStateView(
                                        message: staff.error!,
                                        onRetry: _reload)
                                    : EmptyState(
                                        icon: Icons.call_outlined,
                                        title: 'No call logs yet',
                                        message:
                                            'Calls you make from a lead will appear here, with a recording when one exists.',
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
                              itemCount: staff.callLogs.length,
                              itemBuilder: (context, i) =>
                                  _card(staff.callLogs[i]),
                            ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    // Title is the guardian NAME only — the phone keys below are never
    // used as a title fallback, or a number would leak as the heading.
    final guardian = (m['gurdian_name'] ?? m['guardian_name'] ?? 'Call')
        .toString();
    final phone = (m['gurdian_number'] ??
            m['guardian_number'] ??
            m['phone'] ??
            m['number'] ??
            '')
        .toString();
    final status = (m['status'] ?? '').toString();
    // Call-DB rows carry call_time (not created_at); Manage rows have
    // created_at. The lead name comes from the joined leads row when
    // the backend attaches it.
    final date = (m['call_time'] ?? m['created_at'] ?? m['date'] ?? '')
        .toString();
    final leadName = (m['lead_name'] ?? '').toString();
    final recording = (m['recording_url'] ??
            m['recording'] ??
            m['recording_path'] ??
            '')
        .toString();
    final note = (m['note'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(guardian,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                if (status.isNotEmpty)
                  Pill(status,
                      tone: status.toLowerCase().contains('fail') ||
                              status.toLowerCase().contains('miss')
                          ? PillTone.danger
                          : PillTone.success),
              ],
            ),
            const SizedBox(height: 6),
            if (phone.isNotEmpty)
              _row(Icons.phone_outlined, maskPhone(phone)),
            if (leadName.isNotEmpty)
              _row(Icons.person_outline, leadName),
            if (date.isNotEmpty)
              _row(Icons.schedule_outlined, date.substring(0, date.length > 16 ? 16 : date.length)),
            if (m['duration'] != null)
              _row(Icons.timer_outlined, 'Duration: ${m['duration']}'),
            if (note.isNotEmpty) _row(Icons.note_outlined, note),
            const SizedBox(height: 8),
            if (Provider.of<StaffProvider>(context, listen: false)
                .hasPermission('app.recordings'))
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: recording.isEmpty
                          ? null
                          : () => _openRecording(recording),
                    icon: const Icon(Icons.play_circle_outline, size: 18),
                    label: Text(recording.isEmpty
                        ? 'No recording'
                        : 'Play Recording'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44)),
                  ),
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
