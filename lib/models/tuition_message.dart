/// One message in a per-tuition chat thread.
///
/// Threads live server-side in `tuition_messages` (messaging_backend/):
/// one thread per `tuition_id`, shared by the teacher, the guardian and
/// staff. `senderType` is one of `teacher` | `guardian` | `staff` and is
/// derived server-side from the Sanctum token — the app never claims to be
/// another party. `isMine` is set by the UI from the logged-in teacher id.
class TuitionMessage {
  final int id;
  final int tuitionId;
  final String senderType;
  final int? senderId;
  final String? senderName;
  final String body;
  final DateTime? createdAt;

  const TuitionMessage({
    required this.id,
    required this.tuitionId,
    required this.senderType,
    this.senderId,
    this.senderName,
    required this.body,
    this.createdAt,
  });

  factory TuitionMessage.fromJson(Map<String, dynamic> json) {
    int? asInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse('$v');
    }

    DateTime? asDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v');
    }

    return TuitionMessage(
      id: asInt(json['id']) ?? 0,
      tuitionId: asInt(json['tuition_id']) ?? 0,
      senderType: (json['sender_type'] ?? 'staff').toString(),
      senderId: asInt(json['sender_id']),
      senderName: json['sender_name']?.toString(),
      body: (json['body'] ?? json['message'] ?? '').toString(),
      createdAt: asDate(json['created_at']),
    );
  }

  /// Human label for the sender chip in the chat UI.
  String get senderLabel {
    if (senderName != null && senderName!.trim().isNotEmpty) {
      return senderName!;
    }
    switch (senderType) {
      case 'teacher':
        return 'Teacher';
      case 'guardian':
        return 'Guardian';
      case 'staff':
        return 'BDTuition Staff';
      default:
        return senderType;
    }
  }
}
