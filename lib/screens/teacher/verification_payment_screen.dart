import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/teacher_provider.dart';
import '../../widgets/premium.dart';

/// Verification payment screen (audit item 17).
///
/// Calls the previously dead endpoint POST /verification/payment
/// (ApiConfig.verificationPayment) — the fee that verifies a teacher's
/// account. The teacher picks the tuition, the amount, the payment method
/// and the payment reference (bKash/Nagad transaction id or receipt no.).
///
/// HONEST LIMIT: no server code for this endpoint exists in this repo, so
/// its exact request/response contract is undocumented. This screen sends
/// the fields the endpoint name implies (assignment_id, amount,
/// payment_method, transaction_id) and shows the backend's own success /
/// error message — it never claims the payment went through unless the
/// backend says so. If the deployed backend expects different fields, the
/// ApiService.submitVerificationPayment method is the one place to fix.
class VerificationPaymentScreen extends StatefulWidget {
  const VerificationPaymentScreen({super.key});

  @override
  State<VerificationPaymentScreen> createState() =>
      _VerificationPaymentScreenState();
}

class _VerificationPaymentScreenState
    extends State<VerificationPaymentScreen> {
  final _amountController = TextEditingController();
  final _transactionController = TextEditingController();
  int? _selectedAssignmentId;
  String _method = 'bKash';
  bool _isSubmitting = false;

  static const _methods = ['bKash', 'Nagad', 'Bank transfer', 'Cash'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      if (provider.guardians.isEmpty) provider.loadGuardians();
      if (provider.profileData == null) provider.loadProfile();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _transactionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid payment amount.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    if (_transactionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter the payment transaction / receipt ID.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    final result = await provider.submitVerificationPayment(
      assignmentId: _selectedAssignmentId,
      amount: amount,
      paymentMethod: _method,
      transactionId: _transactionController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    final ok = result['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? (result['message']?.toString() ??
                'Verification payment submitted.')
            : (result['message']?.toString() ??
                'Could not submit the verification payment.')),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
    if (ok) {
      _amountController.clear();
      _transactionController.clear();
      setState(() => _selectedAssignmentId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verification Payment')),
      body: Consumer<TeacherProvider>(
        builder: (context, provider, _) {
          final status =
              (provider.profileData?['status'] ?? '').toString();
          final verified = status.toLowerCase() == 'active' ||
              status.toLowerCase() == 'approved' ||
              status.toLowerCase() == 'verified';
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: verified ? AppTheme.sageSoft : AppTheme.goldSoft,
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusLg),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        verified
                            ? Icons.verified_rounded
                            : Icons.pending_actions_rounded,
                        color: AppTheme.forest,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          verified
                              ? 'Your account is verified ($status). You do not need to pay again.'
                              : 'Pay the verification fee so BDTuition can verify your account and activate your profile.',
                          style: const TextStyle(
                              fontSize: 14, color: AppTheme.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Eyebrow('Payment details'),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  value: _selectedAssignmentId,
                  decoration: const InputDecoration(
                    labelText: 'Tuition (optional)',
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
                DropdownButtonFormField<String>(
                  value: _method,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                    border: OutlineInputBorder(),
                  ),
                  items: _methods
                      .map((m) =>
                          DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => _method = v ?? _method),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _transactionController,
                  decoration: const InputDecoration(
                    labelText: 'Transaction / receipt ID',
                    hintText: 'e.g. bKash TrxID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                LoadingButton(
                  label: 'Submit Verification Payment',
                  loading: _isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Your payment is recorded only after the server confirms it. If the server rejects it, the message above will say why — contact BDTuition support with your transaction ID.',
                  style: TextStyle(fontSize: 13, color: AppTheme.slate),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
