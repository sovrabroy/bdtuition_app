import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import '../../widgets/no_app_access.dart';

/// Real Call-DB leads: rows of mohaqtzn_call.leads (8,055), the call
/// panel's own lead list — NOT the Manage tuitions shown on the
/// "Call Leads" bottom tab (those are /staff/leads). Statuses here are
/// New / Called / Interested / Follow Up, with a status filter and a
/// search box. Each card has a masked Call button (same PBX bridge as
/// the Manage lead detail — the backend rings the staff member's own
/// phone first and bridges to the guardian; the number never comes to
/// the app).
class StaffCallLeadsScreen extends StatefulWidget {
  const StaffCallLeadsScreen({super.key});

  @override
  State<StaffCallLeadsScreen> createState() => _StaffCallLeadsScreenState();
}

class _StaffCallLeadsScreenState extends State<StaffCallLeadsScreen> {
  String _status = '';
  final _searchCtrl = TextEditingController();
  int? _callingId;

  static const _filters = [
    ('', 'All'),
    ('New', 'New'),
    ('Called', 'Called'),
    ('Interested', 'Interested'),
    ('Follow Up', 'Follow Up'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadCallLeads();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false).loadCallLeads(
      status: _status.isEmpty ? null : _status,
      search: _searchCtrl.text.trim().isEmpty
          ? null
          : _searchCtrl.text.trim(),
    );
  }

  Future<void> _callLead(int id) async {
    setState(() => _callingId = id);
    final staff = Provider.of<StaffProvider>(context, listen: false);
    final res = await staff.callCallLead(id);
    if (!mounted) return;
    setState(() => _callingId = null);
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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Call Panel Leads')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search by name or serial',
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
                        onSelected: (_) {
                          setState(() => _status = f.$1);
                          _reload();
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: staff.callLeadsLoading
                      ? const Center(child: CircularProgressIndicator())
                      : staff.callLeads.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 48),
                                staff.error != null
                                    ? ErrorStateView(
                                        message: staff.error!,
                                        onRetry: _reload)
                                    : const EmptyState(
                                        icon: Icons.call_outlined,
                                        title: 'No call leads found',
                                        message:
                                            'Call-panel leads will appear here once they are imported.',
                                      ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: staff.callLeads.length,
                              itemBuilder: (context, i) =>
                                  _card(staff.callLeads[i]),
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
    final canCall = Provider.of<StaffProvider>(context, listen: false)
        .hasPermission('app.call_guardian');
    final id = m['id'];
    final leadId = id is int ? id : int.tryParse('$id') ?? 0;
    final name = (m['name'] ?? 'Lead').toString();
    final serial = (m['serial_no'] ?? '').toString();
    final status = (m['status'] ?? '').toString();
    // Guardian phone is intentionally NOT read here: staff must never
    // see it — they call via the Issabel bridge (Call Guardian button).
    final calling = _callingId == leadId;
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
                if (status.isNotEmpty) _statusChip(status),
              ],
            ),
            const SizedBox(height: 6),
            if (serial.isNotEmpty)
              _row(Icons.confirmation_number_outlined, 'Serial: $serial'),
            if (m['class'] != null)
              _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['area'] != null || m['city'] != null)
              _row(Icons.place_outlined,
                  [m['area'], m['city']].where((e) => e != null).join(', ')),
            if (m['created_at'] != null)
              _row(Icons.schedule_outlined,
                  m['created_at'].toString().substring(0, 10)),
            const SizedBox(height: 10),
            if (canCall)
              SizedBox(
                width: double.infinity,
                child: LoadingButton(
                  label: calling ? 'Calling…' : 'Call Guardian',
                loading: calling,
                onPressed: leadId == 0 ? null : () => _callLead(leadId),
                icon: Icons.call_outlined,
              ),
            ),
            if (canCall) ...[
              const SizedBox(height: 6),
              const Text(
                'The backend rings your own phone first and bridges you '
                'to the guardian.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.slate, fontSize: 12),
              ),
            ] else
              const NoAppAccessNote(),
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
    if (s == 'interested') c = AppTheme.successColor;
    if (s.contains('follow')) c = AppTheme.warningColor;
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
        children: [
          Icon(icon, size: 17, color: AppTheme.sage),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
