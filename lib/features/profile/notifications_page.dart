import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:provider/provider.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;
    if (currentUser == null) return const SizedBox();

    return Scaffold(
      appBar: AppBar(title: const Text("Notifications")),
      // FIX #1: Use StreamBuilder for real-time updates (auto-remove on accept)
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('toUserId', isEqualTo: currentUser.id)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No new notifications."));
          }

          final notifications = snapshot.data!.docs;

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final doc = notifications[index];
              final data = doc.data() as Map<String, dynamic>;
              final type = data['type'];

              if (type == 'connection_request') {
                return _buildConnectionRequestTile(context, doc, data);
              }
              // FIX: Add support for Like and Comment notifications
              if (type == 'like' || type == 'comment') {
                return _buildInteractionTile(context, doc, data);
              }
              return const SizedBox();
            },
          );
        },
      ),
    );
  }

  Widget _buildInteractionTile(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    final type = data['type'];
    final actionText =
        type == 'like' ? "liked your post" : "commented on your post";
    final icon = type == 'like' ? Icons.thumb_up : Icons.comment;
    final color = type == 'like' ? Colors.blue : Colors.green;

    return ListTile(
      leading: CircleAvatar(
        backgroundImage: NetworkImage(data['fromUserAvatar'] ?? ""),
      ),
      title: Text("${data['fromUserName']} $actionText"),
      subtitle: const Text("Tap to view", style: TextStyle(fontSize: 12)),
      trailing: Icon(icon, color: color, size: 20),
      onTap: () {
        // Optional: Navigate to the post if needed, or just dismiss
        // For now, let's mark as read/delete logic if you want
      },
    );
  }

  Widget _buildConnectionRequestTile(
      BuildContext context, DocumentSnapshot doc, Map<String, dynamic> data) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            CircleAvatar(
              backgroundImage: NetworkImage(data['fromUserAvatar'] ?? ""),
              radius: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${data['fromUserName']} ${data['message']}",
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _acceptConnection(context, doc, data),
                          child: const Text("Accept"),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _rejectConnection(doc.id),
                          child: const Text("Ignore"),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }



  Future<void> _acceptConnection(BuildContext context,
      DocumentSnapshot notifDoc, Map<String, dynamic> data) async {
    final currentUser = context.read<AuthProvider>().currentUser!;
    // Data from notification
    final requesterId = data['fromUserId'];

    try {
      // Update BOTH users using a transaction for safety
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // 1. Add Requester ID to My Connections
        final myRef =
            FirebaseFirestore.instance.collection('users').doc(currentUser.id);
        transaction.update(myRef, {
          'connections': FieldValue.arrayUnion([requesterId])
        });

        // 2. Add My ID to Requester's Connections
        final theirRef =
            FirebaseFirestore.instance.collection('users').doc(requesterId);
        transaction.update(theirRef, {
          'connections': FieldValue.arrayUnion([currentUser.id])
        });

        // 3. Delete the notification
        transaction.delete(notifDoc.reference);
      });

      // 4. Create a Conversation (Chat Room) automatically
      // We do this outside the transaction because it creates a new independent document
      // FIX: Use sorted IDs to generate a UNIQUE conversation ID.
      // This prevents duplicate chats showing up for the same two people.
      final List<String> participants = [currentUser.id, requesterId]..sort();
      final String conversationId = "${participants[0]}_${participants[1]}";

      final names = [currentUser.name, data['fromUserName'] ?? 'User'];

      // Use .set with merge: true so if it exists, we just update it, not create a new one.
      await FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .set({
        'participants': participants,
        'names': names,
        'avatars': [currentUser.avatarUrl, data['fromUserAvatar']],
        'lastMessage': 'You are now connected.',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unread': true,
        'senderId': 'system', // System message
      }, SetOptions(merge: true));

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Connection accepted!")));
    } catch (e) {
      debugPrint("Error accepting connection: $e");
    }
  }

  Future<void> _rejectConnection(String docId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(docId)
        .delete();
  }
}
