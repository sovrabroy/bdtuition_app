import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Staff lead detail: full lead info, status change (via the API only) and
/// a call-note field.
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
  bool _loading = true;
  String? _error;
  String _status = 'new';
  final _noteCtrl = TextEditingController();
  bool _savingStatus = false;
  bool _savingNote = false;

  static const _changeableStatuses = ['new', 'contacted', 'available', 'pending'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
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
    if (ok) _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Call note saved' : 'Could not save the note')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                                _lead?['gurdian_name'] ?? _lead?['guardian_name']),
                            _row(Icons.phone_outlined, 'Guardian Phone',
                                _lead?['gurdian_number'] ?? _lead?['guardian_number']),
                            _row(Icons.grade_outlined, 'Class', _lead?['class']),
                            _row(Icons.menu_book_outlined, 'Subjects',
                                _lead?['prefered_subjects'] ?? _lead?['subjects']),
                            _row(Icons.place_outlined, 'Area',
                                [_lead?['area'], _lead?['city']]
                                    .where((e) => e != null)
                                    .join(', ')),
                            _row(Icons.payments_outlined, 'Salary',
                                _lead?['salary'] != null
                                    ? '৳${_lead!['salary']}'
                                    : null),
                            _row(Icons.school_outlined, 'Medium', _lead?['medium']),
                            _row(Icons.schedule_outlined, 'Created',
                                _lead?['created_at']),
                            _row(Icons.info_outline, 'Status',
                                _lead?['status']),
                          ],
                        ),
                      ),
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
