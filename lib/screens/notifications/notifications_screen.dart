import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/app_notification.dart';
import '../../providers/teacher_provider.dart';
import '../../widgets/premium.dart';
import '../demo/demo_dashboard_screen.dart';
import '../tuitions/tuition_detail_screen.dart';

/// In-app notifications inbox (audit item 13).
///
/// Lists the server-side inbox (`teacher_notifications`, messaging_backend/)
/// — one row per push the backend sent — with an unread count, pull to
/// refresh, and a deep-link: tapping a tuition notification opens that
/// tuition, a demo notification opens the demo dashboard. Tapping marks the
/// row read on the server (best-effort: the deep-link still happens if the
/// mark-read call fails). Nothing here is faked: until the backend is
/// deployed the screen shows the API error honestly.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TeacherProvider>(context, listen: false);
      provider.loadNotifications();
      provider.loadUnreadCount();
    });
  }

  Future<void> _open(AppNotification n) async {
    final provider = Provider.of<TeacherProvider>(context, listen: false);
    // Mark read first (best-effort), then navigate — a failed mark-read
    // must never block the deep-link.
    await provider.markNotificationRead(n.id);
    if (!mounted) return;

    if (n.tuitionId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TuitionDetailScreen(tuitionId: n.tuitionId!),
        ),
      );
    } else if (n.demoId != null || n.type == 'demo') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DemoDashboardScreen()),
      );
    }
    // type == 'general' (or anything without a target): no destination —
    // the notification body itself is the whole message.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Consumer<TeacherProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.notifications.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.error != null && provider.notifications.isEmpty) {
            return ErrorStateView(
              message: provider.error!,
              onRetry: () => provider.loadNotifications(),
            );
          }
          if (provider.notifications.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'No notifications yet',
              message:
                  'When BDTuition posts a tuition near you or updates a demo, it will appear here.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              await provider.loadNotifications();
              await provider.loadUnreadCount();
            },
            color: AppTheme.forest,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: provider.notifications.length,
              itemBuilder: (context, index) {
                final n = provider.notifications[index];
                return _NotificationTile(
                  notification: n,
                  onTap: () => _open(n),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({required this.notification, required this.onTap});

  IconData get _icon {
    switch (notification.type) {
      case 'tuition':
        return Icons.menu_book_rounded;
      case 'demo':
        return Icons.verified_rounded;
      case 'payment':
        return Icons.account_balance_wallet_rounded;
      case 'message':
        return Icons.chat_bubble_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  String get _timeAgo {
    final created = notification.createdAt;
    if (created == null) return '';
    final diff = DateTime.now().difference(created);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final canOpen = n.tuitionId != null || n.demoId != null || n.type == 'demo';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: n.isRead ? Colors.white : AppTheme.sageSoft,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: n.isRead
                      ? AppTheme.mist
                      : Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon, color: AppTheme.forest, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title.isEmpty ? 'Notification' : n.title,
                            style: TextStyle(
                              fontWeight:
                                  n.isRead ? FontWeight.w600 : FontWeight.w800,
                              fontSize: 14.5,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        if (!n.isRead)
                          Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: AppTheme.forest,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(n.body,
                          style: const TextStyle(
                              fontSize: 13.5, color: AppTheme.slate)),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (_timeAgo.isNotEmpty)
                          Text(_timeAgo,
                              style: const TextStyle(
                                  fontSize: 12, color: AppTheme.muted)),
                        if (canOpen) ...[
                          const Spacer(),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('View',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.forest)),
                              Icon(Icons.chevron_right_rounded,
                                  size: 16, color: AppTheme.forest),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
