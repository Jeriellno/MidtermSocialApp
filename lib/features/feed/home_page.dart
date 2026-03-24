import 'package:flutter/material.dart';
import 'package:linkedout_v2/features/feed/post_card.dart';
import 'package:linkedout_v2/features/feed/story_bar.dart';
import 'package:linkedout_v2/features/profile/profile_page.dart';
import 'package:linkedout_v2/models/post_model.dart';
import 'package:linkedout_v2/models/user_model.dart';
import 'package:share_plus/share_plus.dart';

class HomePage extends StatelessWidget {
  final List<Post> posts;
  final List<Post> stories;
  final List<Post> myStories;
  final Set<String> viewedStoryIds;
  final bool isLoading;
  final Function(Post) onAddStory;
  final Function(List<Post>) onViewStory;
  final Function(String) onLike;
  final Function(String, String) onComment;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadMore;
  final bool isLoadingMore;

  const HomePage({
    super.key,
    required this.posts,
    required this.stories,
    required this.myStories,
    required this.viewedStoryIds,
    required this.isLoading,
    required this.onAddStory,
    required this.onViewStory,
    required this.onLike,
    required this.onComment,
    required this.onRefresh,
    required this.onLoadMore,
    required this.isLoadingMore,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: Column(
        children: [
          StoryBar(
            myStories: myStories,
            stories: stories,
            onAddStory: onAddStory,
            viewedStoryIds: viewedStoryIds,
            onViewStory: onViewStory,
          ),
          const Divider(height: 1),
          Expanded(
            child: posts.isEmpty
                ? Center(
                    child: isLoading
                        ? const CircularProgressIndicator()
                        : const Text(
                            "No posts yet. Connect with others to see updates."))
                : NotificationListener<ScrollNotification>(
                    onNotification: (scrollInfo) {
                      if (!isLoadingMore &&
                          scrollInfo.metrics.pixels ==
                              scrollInfo.metrics.maxScrollExtent) {
                        onLoadMore();
                      }
                      return true;
                    },
                    child: ListView.builder(
                      itemCount: posts.length + 1,
                      itemBuilder: (context, index) {
                        if (index == posts.length) {
                          return isLoadingMore
                              ? const Center(
                                  child: Padding(
                                  padding: EdgeInsets.all(16.0),
                                  child: CircularProgressIndicator(),
                                ))
                              : const SizedBox();
                        }
                        return PostCard(
                          post: posts[index],
                          onLike: () => onLike(posts[index].id),
                          onComment: (text) => onComment(posts[index].id, text),
                          onShare: () async {
                            final post = posts[index];
                            await Share.share(
                                'Check out this post by ${post.authorName}: ${post.content}');
                          },
                          onProfileTap: () {
                            final authorId = posts[index].authorId;
                            if (authorId.isNotEmpty) {
                              Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) => ProfilePage(
                                          userId: authorId,
                                          userPreview: User(
                                              id: authorId,
                                              email: "",
                                              name: posts[index].authorName,
                                              gender: Gender.male))));
                            }
                          },
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
