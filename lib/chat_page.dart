// chat_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:linkedout_v2/features/auth/auth.dart';

/// A page for a single chat conversation.
class ChatPage extends StatefulWidget {
  final Map<String, dynamic> conversation;
  final Future<void> Function(String, String) onSendMessage;

  const ChatPage({
    super.key,
    required this.conversation,
    required this.onSendMessage,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _textController = TextEditingController();

  void _handleSend() async {
    final text = _textController.text;
    if (text.trim().isEmpty) return;

    _textController.clear();
    FocusScope.of(context).unfocus(); // Hide keyboard

    await widget.onSendMessage(widget.conversation['id'] as String, text);

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // If it's a real user conversation, use Firestore Stream
    if (widget.conversation['id'].toString().startsWith("convo_") == false) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.conversation['sender'])),
        body: _buildRealtimeChat(),
      );
    }

    final messages = widget.conversation['messages'] as List;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.conversation['sender'] as String),
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => FocusScope.of(context)
                  .unfocus(), // Hide keyboard when tapping chat area
              child: _buildMessagesList(
                messages,
                onDelete: (index) {
                  setState(() {
                    // Remove message from local list
                    (widget.conversation['messages'] as List).removeAt(index);
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Message deleted")));
                },
              ),
            ),
          ),
          // Typing Indicator
          if (widget.conversation['isTyping'] == true)
            const Padding(
              padding: EdgeInsets.only(left: 16.0, bottom: 8.0),
              child: TypingIndicator(),
            ),
          // Message Input Field
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildRealtimeChat() {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('conversations')
                .doc(widget.conversation['id'])
                .collection('messages')
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snapshot.data!.docs;
              final messages = docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final currentUserId =
                    context.read<AuthProvider>().currentUser?.id;
                return {
                  'id': doc.id, // Capture Firestore Doc ID
                  'text': data['text'] ?? '',
                  'isSentByMe': data['senderId'] == currentUserId,
                };
              }).toList();

              return _buildMessagesList(
                messages,
                onDelete: (index) {
                  final msgId = messages[index]['id'];
                  FirebaseFirestore.instance
                      .collection('conversations')
                      .doc(widget.conversation['id'])
                      .collection('messages')
                      .doc(msgId)
                      .delete();
                },
              );
            },
          ),
        ),
        _buildMessageInput(),
      ],
    );
  }

  Widget _buildMessagesList(List<dynamic> messages,
      {required Function(int index) onDelete}) {
    return ListView.builder(
      reverse: true, // To show latest messages at the bottom
      padding: const EdgeInsets.all(8),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final isSentByMe = message['isSentByMe'] as bool;
        return GestureDetector(
          onLongPress: () {
            showModalBottomSheet(
              context: context,
              builder: (context) => SafeArea(
                child: Wrap(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.delete, color: Colors.red),
                      title: const Text('Delete Message'),
                      onTap: () {
                        Navigator.pop(context);
                        onDelete(index);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
          child: Align(
            alignment:
                isSentByMe ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: isSentByMe
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                message['text'] as String,
                style: TextStyle(
                  color: isSentByMe
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageInput() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              decoration: InputDecoration(
                hintText: "Type a message...",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onSubmitted: (_) => _handleSend(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: _handleSend,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.5, end: 1.0).animate(_controller),
      child: const Text(
        'Typing...',
        style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
      ),
    );
  }
}
