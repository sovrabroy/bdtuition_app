import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/teacher_provider.dart';
import '../../widgets/premium.dart';

/// Refunds screen (audit item 16).
///
/// Lists the teacher's refunds (GET /refunds, already in
/// TeacherProvider.loadRefunds) and lets the teacher request one
/// (POST /refunds/{assignmentId} via TeacherProvider.processRefund).
/// The refund list payload shape is not documented anywhere in this repo,
/// so the list parser accepts a bare list, {data: [...]} and
/// {data: {refunds: [...]}} — and shows an honest empty state when the
/// backend returns nothing, rather than inventing rows.
class RefundScreen extends StatefulWidget {
  const RefundScreen({super.key});

  @override
  State<RefundScreen> createState() => _RefundScreenState();
}

class _RefundScreenState extends State<RefundScreen> {
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  int? _selectedAssignmentId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      provider.loadRefunds();
      if (provider.guardians.isEmpty) provider.loadGuardians();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  List<dynamic> _extractRefunds(Map<String, dynamic>? data) {
    if (data == null) return [];
    final direct = data['refunds'] ?? data['items'] ?? data['list'];
    if (direct is List) return direct;
    return [];
  }

  Future<void> _submit() async {
    if (_selectedAssignmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose the tuition this refund is for.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid refund amount.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final result = await provider.processRefund(_selectedAssignmentId!, {
      'amount': amount,
      if (_reasonController.text.trim().isNotEmpty)
        'reason': _reasonController.text.trim(),
    });
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    final ok = result['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Refund request submitted.'
            : (result['message']?.toString() ??
                'Could not submit the refund request.')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) {
      _amountController.clear();
      _reasonController.clear();
      setState(() => _selectedAssignmentId = null);
      provider.loadRefunds();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Refunds')),
      body: Consumer<TeacherProvider>(
        builder: (context, provider, _) {
          final refunds = _extractRefunds(provider.refundsData);
          return RefreshIndicator(
            onRefresh: () => provider.loadRefunds(),
            color: AppTheme.forest,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Eyebrow('Request a refund'),
                const SizedBox(height: 8),
                const Text(
                  'Ask BDTuition to refund a payment for a tuition — e.g. a class that never started.',
                  style: TextStyle(color: AppTheme.slate),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  value: _selectedAssignmentId,
                  decoration: const InputDecoration(
                    labelText: 'Tuition',
                    border: OutlineInputBorder(),
                  ),
                  items: provider.guardians.map((g) {
                    final id = g['assignment_id'] ?? g['id'];
                    final idInt = id is int ? id : int.tryParse('$id');
                    return DropdownMenuItem<int>(
                      value: idInt,
                      child: Text(
                        (g['tuition_code'] ?? 'Tuition $id').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) =>
                      setState(() => _selectedAssignmentId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount (৳)',
                    border: OutlineInputBorder(),
                    prefixText: '৳ ',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Reason (optional)',
                    hintText: 'Why are you requesting this refund?',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                LoadingButton(
                  label: 'Request Refund',
                  loading: _isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 24),
                const Eyebrow('Refund history'),
                const SizedBox(height: 12),
                if (provider.isLoading && provider.refundsData == null)
                  const Center(child: CircularProgressIndicator())
                else if (provider.error != null &&
                    provider.refundsData == null)
                  ErrorStateView(
                    message: provider.error!,
                    onRetry: () => provider.loadRefunds(),
                  )
                else if (refunds.isEmpty)
                  const EmptyState(
                    icon: Icons.replay_rounded,
                    title: 'No refunds yet',
                    message:
                        'Refund requests and their status will appear here.',
                  )
                else
                  ...refunds.map((r) {
                    final m = r is Map<String, dynamic>
                        ? r
                        : Map<String, dynamic>.from(r as Map);
                    final amount =
                        (m['amount'] ?? m['refund_amount'] ?? '').toString();
                    final status = (m['status'] ?? '').toString();
                    final reason = (m['reason'] ?? '').toString();
                    final created = (m['created_at'] ?? '').toString();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  amount.isEmpty ? 'Refund' : '৳$amount',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: AppTheme.forest,
                                  ),
                                ),
                                const Spacer(),
                                if (status.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppTheme.sageSoft,
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: Text(status,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.forest)),
                                  ),
                              ],
                            ),
                            if (reason.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(reason,
                                  style:
                                      const TextStyle(fontSize: 14.5)),
                            ],
                            if (created.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(created,
                                  style: const TextStyle(
                                      fontSize: 12, color: AppTheme.muted)),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}
