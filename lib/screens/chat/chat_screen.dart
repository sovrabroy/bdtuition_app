import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/tuition_message.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guardian_provider.dart';
import '../../providers/staff_provider.dart';
import '../../providers/teacher_provider.dart';
import '../../services/chat_source.dart';
import '../../widgets/premium.dart';

/// Which role is opening the chat. The server derives `sender_type` from
/// the Sanctum token, so the screen only ever sends as the logged-in role.
enum ChatRole { teacher, guardian, staff }

/// Shared per-tuition chat screen (audit item 14).
///
/// One thread per tuition, shared by teacher / guardian / staff through the
/// same endpoints (messaging_backend/): GET/POST /tuitions/{id}/messages.
/// All three providers implement [ChatSource], so this one screen serves
/// every role — see messaging_backend/README.md.
///
/// Polls for new messages every 15 s while open (no websocket/FCM data
/// channel is assumed). Empty threads show an honest empty state, never
/// fake messages.
class ChatScreen extends StatefulWidget {
  final int tuitionId;
  final String title;
  final ChatRole role;

  const ChatScreen({
    super.key,
    required this.tuitionId,
    this.title = 'Tuition Chat',
    this.role = ChatRole.teacher,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _pollTimer;
  bool _isSending = false;

  late final ChatSource _source;
  late final String _ownSenderType;
  int? _ownId;

  int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse('$v');
  }

  @override
  void initState() {
    super.initState();
    switch (widget.role) {
      case ChatRole.guardian:
        final provider =
            Provider.of<GuardianProvider>(context, listen: false);
        _source = provider;
        _ownSenderType = 'guardian';
        _ownId = _asInt(provider.guardian?['id']);
      case ChatRole.staff:
        final provider = Provider.of<StaffProvider>(context, listen: false);
        _source = provider;
        _ownSenderType = 'staff';
        _ownId = _asInt(provider.staff?['id']);
      case ChatRole.teacher:
        final provider =
            Provider.of<TeacherProvider>(context, listen: false);
        _source = provider;
        _ownSenderType = 'teacher';
        _ownId = _asInt(
            Provider.of<AuthProvider>(context, listen: false).teacher?['id']);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    // Poll for replies while the thread is open.
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final lastId = _source.chatMessages.isEmpty
          ? null
          : _source.chatMessages.last.id;
      _source.loadTuitionMessages(widget.tuitionId, afterId: lastId);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _source.loadTuitionMessages(widget.tuitionId);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final ok = await _source.sendTuitionMessage(widget.tuitionId, text);
    if (!mounted) return;
    setState(() => _isSending = false);
    if (ok) {
      _controller.clear();
      _scrollToBottom();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_source.error ?? 'Could not send message.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: AnimatedBuilder(
              animation: _source as Listenable,
              builder: (context, _) {
                if (_source.isLoading && _source.chatMessages.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (_source.error != null && _source.chatMessages.isEmpty) {
                  return ErrorStateView(
                    message: _source.error!,
                    onRetry: _load,
                  );
                }
                if (_source.chatMessages.isEmpty) {
                  return const EmptyState(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'No messages yet',
                    message:
                        'Say hello about this tuition. Messages are shared with the teacher, the guardian and BDTuition staff.',
                  );
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  itemCount: _source.chatMessages.length,
                  itemBuilder: (context, index) {
                    final msg = _source.chatMessages[index];
                    final isMine = msg.senderType == _ownSenderType &&
                        (_ownId == null || msg.senderId == _ownId);
                    return _MessageBubble(message: msg, isMine: isMine);
                  },
                );
              },
            ),
          ),
          const HairlineDivider(),
          SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 4,
                      minLines: 1,
                      decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending ? null : _send,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final TuitionMessage message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  String get _time {
    final created = message.createdAt;
    if (created == null) return '';
    final h = created.hour.toString().padLeft(2, '0');
    final m = created.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMine ? AppTheme.forest : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
          border: isMine ? null : Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  message.senderLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.forest,
                  ),
                ),
              ),
            Text(
              message.body,
              style: TextStyle(
                fontSize: 14.5,
                color: isMine ? Colors.white : AppTheme.ink,
              ),
            ),
            if (_time.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _time,
                  style: TextStyle(
                    fontSize: 11,
                    color: isMine
                        ? Colors.white.withOpacity(0.7)
                        : AppTheme.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
