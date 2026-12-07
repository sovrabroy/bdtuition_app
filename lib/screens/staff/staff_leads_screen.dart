import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../utils/phone_mask.dart';
import '../../widgets/premium.dart';
import 'staff_lead_detail_screen.dart';

/// Staff leads list: tuitions/leads from the live staff API, with a status
/// filter and a search box. Tap a lead to open its detail (status change +
/// call note). Empty = honestly empty, with refresh.
class StaffLeadsScreen extends StatefulWidget {
  const StaffLeadsScreen({super.key});

  @override
  State<StaffLeadsScreen> createState() => _StaffLeadsScreenState();
}

class _StaffLeadsScreenState extends State<StaffLeadsScreen> {
  String _status = '';
  final _searchCtrl = TextEditingController();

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
      Provider.of<StaffProvider>(context, listen: false).loadLeads();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false).loadLeads(
      status: _status.isEmpty ? null : _status,
      search: _searchCtrl.text.trim().isEmpty
          ? null
          : _searchCtrl.text.trim(),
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
                  hintText: 'Search by guardian, area or code',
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                child: staff.leadsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : staff.leads.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 48),
                              staff.error != null
                                  ? ErrorStateView(
                                      message: staff.error!,
                                      onRetry: _reload)
                                  : EmptyState(
                                      icon: Icons.call_outlined,
                                      title: 'No leads found',
                                      message: _status.isEmpty
                                          ? 'There are no leads yet. Pull down to refresh.'
                                          : 'No leads with this status. Try another filter.',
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
                            itemCount: staff.leads.length,
                            itemBuilder: (context, i) =>
                                _leadCard(staff.leads[i]),
                          ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _leadCard(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final id = m['id'];
    final code = (m['tuition_code'] ?? m['code'] ?? '').toString();
    final guardian = (m['gurdian_name'] ?? m['guardian_name'] ?? 'Guardian').toString();
    final phone = (m['gurdian_number'] ?? m['guardian_number'] ?? m['phone'] ?? '').toString();
    final status = (m['status'] ?? 'new').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        onTap: id == null
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StaffLeadDetailScreen(
                      leadId: id is int ? id : int.tryParse('$id') ?? 0,
                      leadTitle: code.isEmpty ? guardian : code,
                    ),
                  ),
                ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    code.isEmpty ? guardian : code,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                _statusChip(status),
              ],
            ),
            const SizedBox(height: 6),
            if (code.isNotEmpty) _row(Icons.person_outline, guardian),
            if (phone.isNotEmpty)
              _row(Icons.phone_outlined, maskPhone(phone)),
            if (m['class'] != null) _row(Icons.grade_outlined, 'Class: ${m['class']}'),
            if (m['area'] != null || m['city'] != null)
              _row(Icons.place_outlined,
                  [m['area'], m['city']].where((e) => e != null).join(', ')),
            if (m['salary'] != null) _row(Icons.payments_outlined, 'Salary ৳${m['salary']}'),
            if (m['created_at'] != null)
              _row(Icons.schedule_outlined,
                  m['created_at'].toString().substring(0, 10)),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color c = AppTheme.textSecondary;
    if (s.contains('new') || s.contains('pending')) c = AppTheme.warningColor;
    if (s.contains('contact')) c = AppTheme.sage;
    if (s.contains('book')) c = AppTheme.successColor;
    if (s.contains('cancel')) c = AppTheme.errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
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
