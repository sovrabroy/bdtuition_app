import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/staff_provider.dart';
import '../../widgets/premium.dart';

/// Staff notifications inbox: unread badge count, unread-first list,
/// tap a notification to mark it read, pull-to-refresh.
class StaffNotificationsScreen extends StatefulWidget {
  const StaffNotificationsScreen({super.key});

  @override
  State<StaffNotificationsScreen> createState() =>
      _StaffNotificationsScreenState();
}

class _StaffNotificationsScreenState extends State<StaffNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = Provider.of<StaffProvider>(context, listen: false);
      staff.loadStaffNotifications();
      staff.loadUnreadCount();
    });
  }

  Future<void> _reload() async {
    final staff = Provider.of<StaffProvider>(context, listen: false);
    await staff.loadStaffNotifications();
    await staff.loadUnreadCount();
  }

  Future<void> _open(dynamic item) async {
    final m = item as Map<String, dynamic>? ?? {};
    final id = m['id'];
    final nid = id is int ? id : int.tryParse('$id') ?? 0;
    final isRead = m['is_read'] == true || m['is_read'] == 1;
    if (nid == 0 || isRead) return;
    await Provider.of<StaffProvider>(context, listen: false)
        .markStaffNotificationRead(nid);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Consumer<StaffProvider>(
        builder: (context, staff, _) {
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Icon(Icons.notifications_outlined,
                        color: AppTheme.forest),
                    const SizedBox(width: 8),
                    Text(
                      staff.unreadCount > 0
                          ? '${staff.unreadCount} unread'
                          : 'All caught up',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: () => _reload(),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (staff.notificationsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (staff.staffNotifications.isEmpty)
                  staff.error != null
                      ? ErrorStateView(
                          message: staff.error!, onRetry: _reload)
                      : const EmptyState(
                          icon: Icons.notifications_none_outlined,
                          title: 'Kono notification nei',
                          message:
                              'Kono notification nei. Notun kichu ashle ekhane dekhabe.',
                        )
                else
                  ...staff.staffNotifications.map((n) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _card(n),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(dynamic item) {
    final m = item as Map<String, dynamic>? ?? {};
    final title = (m['title'] ?? 'Notification').toString();
    final body = (m['body'] ?? m['message'] ?? '').toString();
    final kind = (m['kind'] ?? '').toString();
    final date = (m['created_at'] ?? '').toString();
    final isRead = m['is_read'] == true || m['is_read'] == 1;
    return PremiumCard(
      onTap: isRead ? null : () => _open(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isRead
                    ? Icons.notifications_none_outlined
                    : Icons.notifications_active_outlined,
                color: isRead ? AppTheme.muted : AppTheme.forest,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            isRead ? FontWeight.w600 : FontWeight.w800)),
              ),
              if (!isRead)
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppTheme.forest,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(body, style: const TextStyle(fontSize: 13)),
          ],
          if (kind.isNotEmpty || date.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (kind.isNotEmpty) kind,
                if (date.isNotEmpty)
                  date.substring(0, date.length > 16 ? 16 : date.length),
              ].join(' • '),
              style: const TextStyle(color: AppTheme.slate, fontSize: 12),
            ),
          ],
          if (!isRead) ...[
            const SizedBox(height: 6),
            const Text(
              'Tap to mark as read',
              style: TextStyle(color: AppTheme.slate, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
