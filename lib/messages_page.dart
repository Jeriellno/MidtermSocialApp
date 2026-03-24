// messages_page.dart
import 'package:flutter/material.dart';
import 'package:linkedout_v2/chat_page.dart';

/// A dedicated page to display the list of messages.
class MessagesPage extends StatelessWidget {
  final List<Map<String, dynamic>> conversations;
  final Future<void> Function(String, String) onSendMessage;
  final Function(String) onDeleteConversation;

  const MessagesPage({
    super.key,
    required this.conversations,
    required this.onSendMessage,
    required this.onDeleteConversation,
  });

  @override
  Widget build(BuildContext context) {
    // The onTap handler for the ListTile needs access to the ChatPage, which is defined in chat_page.dart
    if (conversations.isEmpty) {
      return const Center(
        child: Text("No messages yet", style: TextStyle(color: Colors.grey)),
      );
    }
    return ListView.builder(
      itemCount: conversations.length,
      itemBuilder: (context, index) {
        final convo = conversations[index];
        final lastMessage = (convo['messages'] as List).first;
        final bool isUnread = convo['unread'] as bool;

        return Dismissible(
          key: Key(convo['id']),
          direction: DismissDirection.endToStart,
          background: Container(
            color: Colors.red,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (direction) {
            onDeleteConversation(convo['id']);
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Conversation deleted")));
          },
          child: ListTile(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ChatPage(
                    conversation: convo,
                    onSendMessage: onSendMessage,
                  ),
                ),
              );
            },
            leading: CircleAvatar(
              backgroundImage: NetworkImage(convo['avatar']! as String),
            ),
            title: Text(
              convo['sender']! as String,
              style: TextStyle(
                fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            subtitle: Text(
              lastMessage['text']! as String,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
                color: isUnread
                    ? Theme.of(context).textTheme.bodyLarge?.color
                    : Colors.grey,
              ),
            ),
            trailing: Text(lastMessage['timestamp']! as String,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ),
        );
      },
    );
  }
}
