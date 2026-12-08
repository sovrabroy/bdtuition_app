import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Areas (M36): the Manage website's Area list — the same areas the
/// tuition form offers. List, add (name + optional city) and delete.
/// The backend probes the real `areas` table and only touches
/// columns that exist ('area' is the one the website proves).
class StaffAreasScreen extends StatefulWidget {
  const StaffAreasScreen({super.key});

  @override
  State<StaffAreasScreen> createState() => _StaffAreasScreenState();
}

class _StaffAreasScreenState extends State<StaffAreasScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadAreas();
    });
  }

  void _snack(String message, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? AppTheme.successColor : AppTheme.errorColor,
      ),
    );
  }

  Future<void> _addArea() async {
    final nameCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Area'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'Area name',
                hintText: 'e.g. Dhanmondi',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cityCtrl,
              maxLength: 255,
              decoration: const InputDecoration(
                labelText: 'City (optional)',
                hintText: 'e.g. Dhaka',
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
              child: const Text('Add')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      _snack('Area name is required.', ok: false);
      return;
    }
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .createArea(name,
            city: cityCtrl.text.trim().isEmpty
                ? null
                : cityCtrl.text.trim());
    _snack((res['message'] ?? 'Could not add the area').toString(),
        ok: res['success'] == true);
  }

  Future<void> _deleteArea(int id, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete area?'),
        content: Text('Delete "$label"?'),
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
    final res = await Provider.of<StaffProvider>(context, listen: false)
        .deleteArea(id);
    if (!mounted) return;
    _snack((res['message'] ?? 'Could not delete the area').toString(),
        ok: res['success'] == true);
  }

  @override
  Widget build(BuildContext context) {
    final canAreas = Provider.of<StaffProvider>(context)
        .hasPermission('app.areas');
    return Scaffold(
      appBar: AppBar(title: const Text('Areas')),
      floatingActionButton: canAreas
          ? FloatingActionButton.extended(
              onPressed: _addArea,
              icon: const Icon(Icons.add_outlined),
              label: const Text('Add Area'),
            )
          : null,
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: staff.loadAreas,
            child: staff.areasLoading
                ? const Center(child: CircularProgressIndicator())
                : staff.areas.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 48),
                          staff.error != null
                              ? ErrorStateView(
                                  message: staff.error!,
                                  onRetry: staff.loadAreas)
                              : EmptyState(
                                  icon: Icons.place_outlined,
                                  title: 'No areas yet',
                                  message:
                                      'Add the first area — it will appear in the tuition form.',
                                  action: staff.hasPermission('app.areas')
                                      ? OutlinedButton.icon(
                                          onPressed: _addArea,
                                          icon:
                                              const Icon(Icons.add_outlined),
                                          label: const Text('Add Area'),
                                        )
                                      : null,
                                ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: staff.areas.length,
                        itemBuilder: (context, i) {
                          final m =
                              staff.areas[i] as Map<String, dynamic>? ?? {};
                          final name = (m['area'] ?? '').toString();
                          final city = (m['city'] ?? '').toString();
                          final id = m['id'];
                          final idInt =
                              id is int ? id : int.tryParse('$id');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PremiumCard(
                              child: Row(
                                children: [
                                  const Icon(Icons.place_outlined,
                                      color: AppTheme.sage),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name.isEmpty ? 'Area' : name,
                                          style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800),
                                        ),
                                        if (city.isNotEmpty)
                                          Text(city,
                                              style: const TextStyle(
                                                  color: AppTheme.slate,
                                                  fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                  if (staff.hasPermission('app.areas'))
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 20),
                                      tooltip: 'Delete area',
                                      onPressed: idInt == null
                                          ? null
                                          : () => _deleteArea(idInt,
                                              name.isEmpty ? 'area' : name),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          );
        },
      ),
    );
  }
}
