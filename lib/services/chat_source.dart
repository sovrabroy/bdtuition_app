import '../models/tuition_message.dart';

/// The chat data contract shared by TeacherProvider, GuardianProvider and
/// StaffProvider. The per-tuition chat screen talks to this interface only,
/// so the same screen + endpoints serve all three roles. The server derives
/// `sender_type` from the Sanctum token — the app never sends a sender type.
abstract class ChatSource {
  List<TuitionMessage> get chatMessages;
  bool get isLoading;
  String? get error;
  Future<bool> loadTuitionMessages(int tuitionId, {int? afterId});
  Future<bool> sendTuitionMessage(int tuitionId, String body);
}
