import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Transactions with tabs: All / Receipts / Office Costs. Amounts are
/// shown exactly as the server returns them. When the server reports
/// no transaction tables yet, the empty state says so and names which
/// sources (if any) the server found.
class StaffTransactionsScreen extends StatefulWidget {
  const StaffTransactionsScreen({super.key});

  @override
  State<StaffTransactionsScreen> createState() =>
      _StaffTransactionsScreenState();
}

class _StaffTransactionsScreenState extends State<StaffTransactionsScreen> {
  String _tab = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false)
          .loadTransactions(tab: 'all');
    });
  }

  Future<void> _reload() async {
    await Provider.of<StaffProvider>(context, listen: false)
        .loadTransactions(tab: _tab);
  }

  /// M30 — record a new transaction / receipt / office cost.
  Future<void> _addTransaction() async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String kind = 'receipt';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Add Transaction'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: kind,
                decoration: const InputDecoration(
                    labelText: 'Type', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(
                      value: 'receipt', child: Text('Receipt (income)')),
                  DropdownMenuItem(
                      value: 'office_cost',
                      child: Text('Office Cost (expense)')),
                  DropdownMenuItem(
                      value: 'transaction', child: Text('Transaction')),
                ],
                onChanged: (v) =>
                    setDialog(() => kind = v ?? 'receipt'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                maxLength: 255,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Media fee — tud17430',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount (৳)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final amount = double.tryParse(amountCtrl.text.trim());
    if (amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount.')),
      );
      return;
    }
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .createTransaction(
      kind: kind,
      amount: amount,
      title: titleCtrl.text.trim().isEmpty
          ? null
          : titleCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (res['success'] == true
                ? 'Transaction recorded'
                : 'Could not save the transaction')),
        backgroundColor: res['success'] == true
            ? AppTheme.successColor
            : AppTheme.errorColor,
      ),
    );
  }

  void _setTab(String tab) {
    setState(() => _tab = tab);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = Provider.of<StaffProvider>(context)
        .hasPermission('app.transaction_create');
    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _addTransaction,
              icon: const Icon(Icons.add_outlined),
              label: const Text('Add'),
            )
          : null,
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          final sources = staff.transactionSources;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    _tabChip('all', 'All'),
                    const SizedBox(width: 6),
                    _tabChip('receipts', 'Receipts'),
                    const SizedBox(width: 6),
                    _tabChip('office-costs', 'Office Costs'),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _reload,
                  child: staff.transactionsLoading
                      ? const Center(child: CircularProgressIndicator())
                      : staff.transactions.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 48),
                                staff.error != null
                                    ? ErrorStateView(
                                        message: staff.error!,
                                        onRetry: _reload)
                                    : EmptyState(
                                        icon: Icons.receipt_long_outlined,
                                        title: 'Kono transaction nei',
                                        message: sources.isEmpty
                                            ? 'Kono transaction nei — server-e ekhono kono transaction table pawa jay ni.'
                                            : 'Kono transaction nei. Server-e ei source gulo pawa geche: ${sources.join(', ')}.',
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
                              itemCount: staff.transactions.length,
                              itemBuilder: (context, i) =>
                                  _card(staff.transactions[i]),
                            ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tabChip(String value, String label) {
    final selected = _tab == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.sageSoft,
      onSelected: (_) => _setTab(value),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final title = (m['title'] ?? m['description'] ?? 'Transaction').toString();
    final kind = (m['kind'] ?? m['type'] ?? '').toString();
    final amount = m['amount'];
    final status = (m['status'] ?? '').toString();
    final date = (m['date'] ?? m['created_at'] ?? '').toString();
    final amountText = amount == null ? '—' : '৳$amount';
    final isNegative = amount is num && amount < 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
                ),
                Text(amountText,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isNegative
                            ? AppTheme.errorColor
                            : AppTheme.forest)),
              ],
            ),
            const SizedBox(height: 6),
            if (kind.isNotEmpty)
              _row(Icons.category_outlined, 'Type: $kind'),
            if (status.isNotEmpty)
              _row(Icons.info_outline, 'Status: $status'),
            if (date.isNotEmpty)
              _row(Icons.schedule_outlined,
                  date.substring(0, date.length > 10 ? 10 : date.length)),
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
