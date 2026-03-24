import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/features/profile/profile_page.dart';
import 'package:linkedout_v2/models/user_model.dart';
import 'package:provider/provider.dart';

class NetworkPage extends StatefulWidget {
  final Function(String, String)? onSendMessage;

  const NetworkPage({super.key, this.onSendMessage});

  @override
  State<NetworkPage> createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;

    if (currentUser == null) {
      return const Center(child: CircularProgressIndicator());
    }

    // FIX #2: Add Tabs for "Grow" and "Connections"
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const TabBar(
          tabs: [
            Tab(text: "Grow"),
            Tab(text: "Connections"),
          ],
        ),
        body: TabBarView(
          children: [
            _buildGrowTab(context, currentUser),
            _buildConnectionsTab(context, currentUser),
          ],
        ),
      ),
    );
  }

  // Tab 1: Discovery (Existing Logic)
  Widget _buildGrowTab(BuildContext context, User currentUser) {
    return StreamBuilder<QuerySnapshot>(
      // Fetch all users
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No users found."));
        }

        // Fetch current user data specifically to check 'connections' array
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.id)
              .snapshots(),
          builder: (context, userSnapshot) {
            if (!userSnapshot.hasData) return const SizedBox();

            final userData = userSnapshot.data!.data() as Map<String, dynamic>?;
            final List<String> myConnections =
                List<String>.from(userData?['connections'] ?? []);

            // Filter users: Exclude ME and EXISTING CONNECTIONS
            final users = snapshot.data!.docs.map((doc) {
              return User.fromMap(doc.data() as Map<String, dynamic>, doc.id);
            }).where((u) {
              return u.id != currentUser.id && !myConnections.contains(u.id);
            }).toList();

            if (users.isEmpty) {
              return const Center(
                  child: Text("You are connected with everyone!"));
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              itemBuilder: (context, index) {
                final user = users[index];
                return _buildUserCard(context, currentUser, user);
              },
            );
          },
        );
      },
    );
  }

  // Tab 2: My Connections (New Logic)
  Widget _buildConnectionsTab(BuildContext context, User currentUser) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.id)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final userData = snapshot.data!.data() as Map<String, dynamic>?;
        final List<String> connectionIds =
            List<String>.from(userData?['connections'] ?? []);

        if (connectionIds.isEmpty) {
          return const Center(child: Text("No connections yet."));
        }

        // Fetch user details for each connection ID
        // Firestore 'whereIn' supports up to 10 items. For simplicity in this demo,
        // we fetch all users and filter locally, or batch if needed.
        // Here we use whereIn for efficiency (assuming < 10 connections for demo)
        // If > 10, logic needs to be batched.
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .where(FieldPath.documentId,
                  whereIn: connectionIds.take(10).toList())
              .snapshots(),
          builder: (context, usersSnapshot) {
            if (!usersSnapshot.hasData) return const SizedBox();

            final friends = usersSnapshot.data!.docs.map((doc) {
              return User.fromMap(doc.data() as Map<String, dynamic>, doc.id);
            }).toList();

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: friends.length,
              itemBuilder: (context, index) {
                final friend = friends[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                        backgroundImage: NetworkImage(friend.avatarUrl ?? "")),
                    title: Text(friend.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(friend.headline),
                    trailing: _buildRemoveButton(context, currentUser, friend),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProfilePage(userId: friend.id),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildUserCard(BuildContext context, User currentUser, User user) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProfilePage(userId: user.id),
              ),
            );
          },
          child: CircleAvatar(
            backgroundImage: NetworkImage(user.avatarUrl ?? ""),
          ),
        ),
        title: Text(user.name,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(user.headline.isEmpty ? "No headline" : user.headline),
        trailing: StreamBuilder<QuerySnapshot>(
          // Check if I already sent a request to this person
          stream: FirebaseFirestore.instance
              .collection('notifications')
              .where('fromUserId', isEqualTo: currentUser.id)
              .where('toUserId', isEqualTo: user.id)
              .where('type', isEqualTo: 'connection_request')
              .snapshots(),
          builder: (context, notifSnapshot) {
            bool isPending =
                notifSnapshot.hasData && notifSnapshot.data!.docs.isNotEmpty;

            return ElevatedButton(
              onPressed: isPending
                  ? null // Disable if already pending
                  : () => _sendConnectionRequest(currentUser, user),
              style: ElevatedButton.styleFrom(
                backgroundColor: isPending
                    ? Colors.grey.shade300
                    : Theme.of(context).primaryColor,
                foregroundColor: isPending ? Colors.grey : Colors.white,
              ),
              child: Text(isPending ? "Pending" : "Connect"),
            );
          },
        ),
      ),
    );
  }

  Future<void> _sendConnectionRequest(User me, User targetUser) async {
    try {
      await FirebaseFirestore.instance.collection('notifications').add({
        'type': 'connection_request',
        'status': 'pending',
        'fromUserId': me.id,
        'fromUserName': me.name,
        'fromUserAvatar': me.avatarUrl,
        'toUserId': targetUser.id,
        'timestamp': FieldValue.serverTimestamp(),
        'message': "wants to connect with you.",
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error sending request: $e")),
      );
    }
  }

  Widget _buildRemoveButton(BuildContext context, User me, User friend) {
    return IconButton(
      icon: const Icon(Icons.person_remove, color: Colors.red),
      tooltip: "Remove Connection",
      onPressed: () => _showRemoveDialog(context, me, friend),
    );
  }

  void _showRemoveDialog(BuildContext context, User me, User friend) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Remove Connection?"),
        content: Text(
            "Are you sure you want to remove ${friend.name}? They will be moved back to the 'Grow' tab."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _removeConnection(me, friend);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Remove"),
          ),
        ],
      ),
    );
  }

  Future<void> _removeConnection(User me, User friend) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      final myRef = FirebaseFirestore.instance.collection('users').doc(me.id);
      final theirRef =
          FirebaseFirestore.instance.collection('users').doc(friend.id);

      batch.update(myRef, {
        'connections': FieldValue.arrayRemove([friend.id])
      });
      batch.update(theirRef, {
        'connections': FieldValue.arrayRemove([me.id])
      });

      await batch.commit();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Removed ${friend.name}")));
      }
    } catch (e) {
      debugPrint("Error removing connection: $e");
    }
  }
}
