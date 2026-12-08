import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/call_recording_player.dart';
import '../../widgets/premium.dart';

/// My Calls: stats for the staff member's own calls (Total / Today /
/// Today OK / Today Failed / People / People Today) plus the call-logs
/// list WITH filters — search, date picker and status dropdown
/// (Initiated / Failed, the website's two values). This is the
/// filtered logs screen; the older Call Logs screen carries the same
/// stats, filters and player, so the two stay consistent.
///
/// Recording: an inline in-app player for the SIGNED recording_url
/// the backend returns (30-minute signed URL, see staff_api.php).
/// A call with no recording_url shows 'No recording' honestly;
/// playback needs a real recording on the PBX and cannot be
/// verified from here.
class StaffMyCallsScreen extends StatefulWidget {
  const StaffMyCallsScreen({super.key});

  @override
  State<StaffMyCallsScreen> createState() => _StaffMyCallsScreenState();
}

class _StaffMyCallsScreenState extends State<StaffMyCallsScreen> {
  final _searchCtrl = TextEditingController();
  DateTime? _date;
  String _status = '';

  // Status options — exactly the website's (calls.php): All,
  // Initiated, Failed. Anything else is ignored server-side.
  static const _statuses = ['', 'Initiated', 'Failed'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadMyCallsStats();
      staff.loadCallLogs();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _dateParam =>
      _date == null ? '' : _date!.toIso8601String().substring(0, 10);

  Future<void> _reload() async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    await staff.loadCallLogs(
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
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _date = picked);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Calls')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          final stats = staff.myCallsStats;
          int statOf(String key) {
            final v = stats[key];
            if (v is num) return v.toInt();
            return int.tryParse('$v') ?? 0;
          }

          return RefreshIndicator(
            onRefresh: () async {
              await staff.loadMyCallsStats();
              await _reload();
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (staff.myCallsStatsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  const SectionHeader(
                      eyebrow: 'My Calls',
                      title: 'Call Stats',
                      subtitle: 'Your own calls from the call panel.'),
                  const SizedBox(height: AppTheme.gapMd),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.8,
                    children: [
                      _stat('Total Calls', statOf('total'),
                          Icons.call_outlined),
                      _stat('Today', statOf('today'),
                          Icons.today_outlined),
                      _stat('OK Today', statOf('today_ok'),
                          Icons.check_circle_outline),
                      _stat('Failed Today', statOf('today_failed'),
                          Icons.call_end_outlined),
                      _stat('People', statOf('people'),
                          Icons.people_outline),
                      _stat('People Today', statOf('people_today'),
                          Icons.person_outline),
                    ],
                  ),
                ],
                const SizedBox(height: AppTheme.gapXl),
                const SectionHeader(
                    eyebrow: 'Call Logs',
                    title: 'Call History',
                    subtitle: 'Search, filter by date or status.'),
                const SizedBox(height: AppTheme.gapMd),
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search by name or lead',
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today_outlined,
                            size: 18),
                        label: Text(_date == null
                            ? 'Pick a date'
                            : _dateParam),
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                      ),
                    ),
                    if (_date != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          setState(() => _date = null);
                          _reload();
                        },
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear date',
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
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
                const SizedBox(height: 16),
                if (staff.callLogsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (staff.callLogs.isEmpty)
                  staff.error != null
                      ? ErrorStateView(
                          message: staff.error!, onRetry: _reload)
                      : EmptyState(
                          icon: Icons.call_outlined,
                          title: 'Kono call nei',
                          message:
                              'Kono call nei. Filter change kore abar try korun, ba call korle ekhane ashbe.',
                          action: OutlinedButton.icon(
                            onPressed: _reload,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Refresh'),
                          ),
                        )
                else
                  ...staff.callLogs.map((log) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _card(log),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _stat(String label, int value, IconData icon) {
    return PremiumCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.forest, size: 22),
          const SizedBox(height: 6),
          Text('$value',
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink)),
          Text(label,
              style: const TextStyle(color: AppTheme.slate, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final guardian = (m['gurdian_name'] ?? m['guardian_name'] ?? 'Call')
        .toString();
    final phone = (m['gurdian_number'] ??
            m['guardian_number'] ??
            m['phone'] ??
            m['number'] ??
            '')
        .toString();
    final status = (m['status'] ?? '').toString();
    final date = (m['call_time'] ?? m['created_at'] ?? m['date'] ?? '')
        .toString();
    final leadName = (m['lead_name'] ?? '').toString();
    final recording = (m['recording_url'] ??
            m['recording'] ??
            m['recording_path'] ??
            '')
        .toString();
    final note = (m['note'] ?? '').toString();
    return PremiumCard(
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
          if (phone.isNotEmpty) _row(Icons.phone_outlined, maskPhone(phone)),
          if (leadName.isNotEmpty) _row(Icons.person_outline, leadName),
          if (date.isNotEmpty)
            _row(Icons.schedule_outlined,
                date.substring(0, date.length > 16 ? 16 : date.length)),
          if (m['duration'] != null)
            _row(Icons.timer_outlined, 'Duration: ${m['duration']}'),
          if (note.isNotEmpty) _row(Icons.note_outlined, note),
          const SizedBox(height: 8),
          if (recording.isEmpty)
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.play_circle_outline, size: 18),
              label: const Text('No recording'),
              style:
                  OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            )
          else if (Provider.of<StaffProvider>(context, listen: false)
              .hasPermission('app.recordings'))
            CallRecordingPlayer(url: recording, label: guardian)
          else
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.play_circle_outline, size: 18),
              label: const Text('Recording — no access'),
              style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, 44)),
            ),
        ],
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
