/// One row of the server-side notifications inbox.
///
/// Stored server-side in `teacher_notifications` (messaging_backend/) — one
/// row per push the backend sends — so the inbox survives the OS tray being
/// cleared. The `type` drives the deep-link: `tuition` → tuition detail,
/// `demo` → demo dashboard, anything else → no deep-link, just the message.
class AppNotification {
  final int id;
  final String type;
  final String title;
  final String body;
  final int? tuitionId;
  final int? demoId;
  final bool isRead;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.tuitionId,
    this.demoId,
    required this.isRead,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse('$v');
    }

    DateTime? asDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v');
    }

    return AppNotification(
      id: asInt(json['id']) ?? 0,
      type: (json['type'] ?? 'general').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? json['message'] ?? '').toString(),
      tuitionId: asInt(json['tuition_id']),
      demoId: asInt(json['demo_id']),
      isRead: json['is_read'] == true ||
          json['is_read'] == 1 ||
          json['read_at'] != null,
      createdAt: asDate(json['created_at']),
    );
  }
}
