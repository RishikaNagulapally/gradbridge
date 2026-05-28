import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../models/message_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/messaging_service.dart';

final _messagingService = MessagingService();

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final String otherPersonId;
  final String otherPersonName;
  final String? otherPersonPhoto;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherPersonId,
    required this.otherPersonName,
    this.otherPersonPhoto,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    if (user != null) {
      _messagingService.markAsRead(
        conversationId: widget.conversationId,
        myUid: user.uid,
      );
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _sending = true);
    _msgCtrl.clear();
    try {
      await _messagingService.sendMessage(
        conversationId: widget.conversationId,
        sender: user,
        receiverId: widget.otherPersonId,
        text: text,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showDeleteOptions(BuildContext context, MessageModel msg,
      String myUid) {
    final isSender = msg.senderId == myUid;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            // Copy
            ListTile(
              leading: const Icon(Icons.copy_outlined,
                  color: AppColors.textPrimary),
              title: const Text('Copy'),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: msg.text));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Copied!'),
                      duration: Duration(seconds: 1)),
                );
              },
            ),
            // Delete for me
            ListTile(
              leading: const Icon(Icons.delete_outline,
                  color: AppColors.textSecondary),
              title: const Text('Delete for me'),
              subtitle: const Text('Only you won\'t see this'),
              onTap: () async {
                Navigator.pop(ctx);
                await _messagingService.deleteForMe(
                  conversationId: widget.conversationId,
                  messageId: msg.id,
                  myUid: myUid,
                );
              },
            ),
            // Delete for everyone — only sender can do this
            if (isSender && !msg.deletedForEveryone)
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined,
                    color: AppColors.error),
                title: const Text('Delete for everyone',
                    style: TextStyle(color: AppColors.error)),
                subtitle: const Text('Removes for all participants'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _messagingService.deleteForEveryone(
                    conversationId: widget.conversationId,
                    messageId: msg.id,
                  );
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final myUid = user?.uid ?? '';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primaryLight,
              backgroundImage: widget.otherPersonPhoto != null
                  ? NetworkImage(widget.otherPersonPhoto!)
                  : null,
              child: widget.otherPersonPhoto == null
                  ? Text(
                      widget.otherPersonName.isNotEmpty
                          ? widget.otherPersonName[0]
                          : '?',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Text(widget.otherPersonName,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _messagingService
                  .messagesStream(widget.conversationId),
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primary),
                  );
                }
                final allMessages = snapshot.data ?? [];
                // Filter out messages deleted for me
                final messages = allMessages
                    .where((m) => !m.isDeletedFor(myUid))
                    .toList();

                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.waving_hand_rounded,
                            size: 40, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        Text(
                          'Say hi to ${widget.otherPersonName}!',
                          style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final msg = messages[i];
                    final isMe = msg.senderId == myUid;
                    final showDate = i == 0 ||
                        messages[i].createdAt.day !=
                            messages[i - 1].createdAt.day;

                    return Column(
                      children: [
                        if (showDate)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 12),
                            child: Text(
                              _formatDate(msg.createdAt),
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textHint),
                            ),
                          ),
                        _MessageBubble(
                          msg: msg,
                          isMe: isMe,
                          onLongPress: () => _showDeleteOptions(
                              context, msg, myUid),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          // Input
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: TextField(
                      controller: _msgCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        filled: false,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _send,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(23),
                    ),
                    child: _sending
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.send_rounded,
                            color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day) return 'Today';
    final yesterday = now.subtract(const Duration(days: 1));
    if (dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day) return 'Yesterday';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel msg;
  final bool isMe;
  final VoidCallback onLongPress;

  const _MessageBubble({
    required this.msg,
    required this.isMe,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDeleted = msg.deletedForEveryone;

    return GestureDetector(
      onLongPress: isDeleted ? null : onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) ...[
              CircleAvatar(
                radius: 14,
                backgroundColor: AppColors.primaryLight,
                backgroundImage: msg.senderPhoto != null
                    ? NetworkImage(msg.senderPhoto!)
                    : null,
                child: msg.senderPhoto == null
                    ? Text(
                        msg.senderName.isNotEmpty
                            ? msg.senderName[0]
                            : '?',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDeleted
                      ? AppColors.surface
                      : isMe
                          ? AppColors.primary
                          : Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMe ? 18 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 18),
                  ),
                  border: isMe && !isDeleted
                      ? null
                      : Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isDeleted)
                          const Icon(Icons.block_rounded,
                              size: 14, color: AppColors.textHint),
                        if (isDeleted) const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            isDeleted
                                ? 'This message was deleted'
                                : msg.text,
                            style: TextStyle(
                              fontSize: 14,
                              fontStyle: isDeleted
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              color: isDeleted
                                  ? AppColors.textHint
                                  : isMe
                                      ? Colors.white
                                      : AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 10,
                        color: isMe && !isDeleted
                            ? Colors.white.withValues(alpha: 0.7)
                            : AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isMe) const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
