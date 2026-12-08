import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';
import 'staff_demo_schedule_screen.dart';

/// Staff demo/visit verifications: demos scheduled for the staff member's
/// leads, with their OTP verification status. Read from the live staff API;
/// the backend returns an empty list when no demo table exists yet.
/// "Schedule Demo" books a new one (same demo_schedules table as the
/// teacher flow).
class StaffDemosScreen extends StatefulWidget {
  const StaffDemosScreen({super.key});

  @override
  State<StaffDemosScreen> createState() => _StaffDemosScreenState();
}

class _StaffDemosScreenState extends State<StaffDemosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StaffProvider>(context, listen: false).loadDemos();
    });
  }

  Future<void> _openSchedule() async {
    final scheduled = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const StaffDemoScheduleScreen(),
      ),
    );
    if (scheduled == true && mounted) {
      Provider.of<StaffProvider>(context, listen: false).loadDemos();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDemos = Provider.of<StaffProvider>(context)
        .hasPermission('app.demos');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Demo Classes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_outlined),
            tooltip: 'Schedule demo',
            onPressed: canDemos ? _openSchedule : null,
          ),
        ],
      ),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: staff.loadDemos,
            child: staff.demosLoading
                ? const Center(child: CircularProgressIndicator())
                : staff.demos.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 48),
                          staff.error != null
                              ? ErrorStateView(
                                  message: staff.error!,
                                  onRetry: staff.loadDemos)
                              : EmptyState(
                                  icon: Icons.school_outlined,
                                  title: 'No demos scheduled',
                                  message:
                                      'Demo classes scheduled for your leads will appear here with their verification status.',
                                  action: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (staff.hasPermission('app.demos'))
                                        ElevatedButton.icon(
                                          onPressed: _openSchedule,
                                          icon: const Icon(
                                              Icons.add_outlined,
                                              size: 19),
                                          label:
                                              const Text('Schedule Demo'),
                                        ),
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: staff.loadDemos,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Refresh'),
                                      ),
                                    ],
                                  ),
                                ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: staff.demos.length,
                        itemBuilder: (context, i) => _card(staff.demos[i]),
                      ),
          );
        },
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final title = (m['tuition_code'] ??
            m['code'] ??
            m['title'] ??
            'Demo')
        .toString();
    final status = (m['status'] ?? m['verification_status'] ?? '').toString();
    final when = (m['scheduled_at'] ?? m['date'] ?? m['created_at'] ?? '')
        .toString();
    final verified = (m['verified'] == true ||
        m['otp_verified'] == true ||
        status.toLowerCase().contains('verif'));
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
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
                Pill(verified ? 'Verified' : (status.isEmpty ? 'Pending' : status),
                    tone: verified ? PillTone.success : PillTone.warning),
              ],
            ),
            const SizedBox(height: 6),
            if (when.isNotEmpty)
              _row(Icons.schedule_outlined,
                  when.substring(0, when.length > 16 ? 16 : when.length)),
            if (m['teacher_name'] != null)
              _row(Icons.person_outline, 'Teacher: ${m['teacher_name']}'),
            if (m['gurdian_name'] != null)
              _row(Icons.family_restroom_outlined,
                  'Guardian: ${m['gurdian_name']}'),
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
