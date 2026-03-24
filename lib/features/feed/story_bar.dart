// features/feed/story_bar.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/models/post_model.dart';

/// A widget that displays a horizontal list of active connections (Online Status).
class StoryBar extends StatelessWidget {
  // NOTE: Parameters are kept to maintain backward compatibility with HomePage
  final List<Post> stories;
  final List<Post> myStories;
  final Function(Post) onAddStory;
  final Set<String> viewedStoryIds;
  final Function(List<Post>) onViewStory;

  const StoryBar({
    super.key,
    required this.myStories,
    required this.stories,
    required this.onAddStory,
    required this.viewedStoryIds,
    required this.onViewStory,
  });

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;
    if (currentUser == null) return const SizedBox.shrink();

    return Container(
      height: 110,
      color: Theme.of(context).colorScheme.surface,
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.id)
            .snapshots(),
        builder: (context, userSnapshot) {
          if (!userSnapshot.hasData) return const SizedBox();

          final userData = userSnapshot.data!.data() as Map<String, dynamic>?;
          final List<dynamic> connectionIds = userData?['connections'] ?? [];

          if (connectionIds.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  "Connect with people to see their status",
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
            );
          }

          // Firestore 'whereIn' limitation: max 10 for safety
          final idsToQuery = connectionIds.take(10).toList();

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .where(FieldPath.documentId, whereIn: idsToQuery)
                .snapshots(),
            builder: (context, friendsSnapshot) {
              if (!friendsSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final friends = friendsSnapshot.data!.docs;

              // Sorting: Online (Green) first, Offline (Grey) last
              friends.sort((a, b) {
                final aData = a.data() as Map<String, dynamic>;
                final bData = b.data() as Map<String, dynamic>;
                final bool aOnline = aData['isOnline'] ?? false;
                final bool bOnline = bData['isOnline'] ?? false;

                if (aOnline == bOnline) return 0;
                return aOnline ? -1 : 1; // True comes first
              });

              return ListView.builder(
                padding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: friends.length,
                itemBuilder: (context, index) {
                  final friendData =
                      friends[index].data() as Map<String, dynamic>;
                  final bool isOnline = friendData['isOnline'] ?? false;
                  final String name = friendData['name'] ?? 'User';
                  final String avatarUrl = friendData['avatarUrl'] ?? '';

                  return Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Column(
                      children: [
                        Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  // Green for online, Grey for offline
                                  color: isOnline
                                      ? Colors.green
                                      : Colors.grey.shade300,
                                  width: 3,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 30,
                                backgroundImage: avatarUrl.isNotEmpty
                                    ? NetworkImage(avatarUrl)
                                    : null,
                                child: avatarUrl.isEmpty
                                    ? const Icon(Icons.person)
                                    : null,
                              ),
                            ),
                            // Status Dot
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: isOnline ? Colors.green : Colors.grey,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        Theme.of(context).colorScheme.surface,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 60,
                          child: Text(
                            name.split(' ')[0],
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
