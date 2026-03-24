// features/feed/main_navigation.dart
import 'dart:async'; // Added for StreamSubscription
import 'dart:convert'; // Added for jsonEncode
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:linkedout_v2/core/app_drawer.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/features/feed/home_page.dart';
import 'package:linkedout_v2/features/feed/story_view_page.dart';
import 'package:linkedout_v2/jobs_page.dart';
import 'package:linkedout_v2/messages_page.dart';
import 'package:linkedout_v2/network_page.dart';
import 'package:linkedout_v2/create_post_dialog.dart';
import 'package:linkedout_v2/features/profile/notifications_page.dart';
import 'package:linkedout_v2/features/profile/profile_page.dart';
import 'package:linkedout_v2/models/post_model.dart';
import 'package:linkedout_v2/models/user_model.dart';
import 'package:provider/provider.dart';

class MainNavigation extends StatefulWidget {
  final String apiKey;

  const MainNavigation({super.key, required this.apiKey});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  int _unreadMessages = 0;
  bool _hasNewMessage = false;
  int _unreadNotifications = 0;
  bool _hasNewNotification = false;
  List<DocumentSnapshot> _notifications = [];
  List<Map<String, dynamic>> _conversations = [];
  User? get _currentUser => context.read<AuthProvider>().currentUser;
  final List<Post> _posts = [];
  final List<Post> _stories = [];
  final List<Post> _myStories = [];
  List<String> _connections = [];
  final Set<String> _viewedStoryIds = {};
  bool _isLoadingFeed =
      true; // BAGONG VARIABLE: Para alam natin kung nagloload pa
  bool _isFetchingMore = false;
  DocumentSnapshot? _lastPostDocument;

  // Added subscriptions variables to manage listeners properly
  StreamSubscription? _postsSubscription;
  StreamSubscription? _storiesSubscription;
  StreamSubscription?
      _myStoriesSubscription; // FIX: Added separate subscription for my stories

  void _markStoryAsViewed(String storyId) {
    setState(() {
      _viewedStoryIds.add(storyId);
    });
  }

  // FIX #3: Record who viewed the story in Firestore
  Future<void> _recordStoryView(String storyId) async {
    final user = _currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('stories').doc(storyId).update({
      'viewers': FieldValue.arrayUnion([user.id])
    });
  }

  Future<void> _deleteStory(String storyId) async {
    // FIX: Tanggalin agad sa screen (Optimistic Update) para makita mong nawala agad
    setState(() {
      _myStories.removeWhere((s) => s.id == storyId);
      _stories.removeWhere((s) => s.id == storyId);
    });

    try {
      await FirebaseFirestore.instance
          .collection('stories')
          .doc(storyId)
          .delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Story deleted")),
        );
      }
    } catch (e) {
      debugPrint("Error deleting story: $e");
    }
  }

  Future<void> _handleLike(String postId) async {
    final currentUserId = _currentUser?.id;
    if (currentUserId == null) return;

    // 1. Find the post locally
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    final post = _posts[idx];
    final bool wasLiked = post.isLiked;

    // 2. Optimistic Update: Update UI immediately
    // FIX: Increment/Decrement locally so user sees the count change immediately
    final newLikes = wasLiked ? (post.likes - 1) : (post.likes + 1);

    setState(() {
      _posts[idx] = post.copyWith(
        isLiked: !wasLiked,
        likes: newLikes < 0 ? 0 : newLikes,
      );
    });

    try {
      final postRef =
          FirebaseFirestore.instance.collection('posts').doc(postId);

      // 3. Update Firestore (Atomic Increment/Decrement)
      if (wasLiked) {
        // Unlike: Remove ID & Decrement count
        await postRef.update({
          'likes': FieldValue.increment(-1),
          'likedBy': FieldValue.arrayRemove([currentUserId]),
        });
      } else {
        // Like: Add ID & Increment count
        await postRef.update({
          'likes': FieldValue.increment(1),
          'likedBy': FieldValue.arrayUnion([currentUserId]),
        });

        // 4. Send Notification (only when Liking)
        if (post.authorId.isNotEmpty && post.authorId != currentUserId) {
          FirebaseFirestore.instance.collection('notifications').add({
            'toUserId': post.authorId,
            'fromUserId': currentUserId,
            'fromUserName': _currentUser?.name,
            'fromUserAvatar': _currentUser?.avatarUrl,
            'type': 'like',
            'postId': postId,
            'status': 'unread',
            'timestamp': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      debugPrint('Like error: $e');
      // Rollback: Ibalik sa dati kung nag-fail ang internet/database
      if (mounted) {
        setState(() {
          _posts[idx] = post; // Revert
        });
      }
    }
  }

  void _handleComment(String postId, String comment) async {
    final user = _currentUser;
    if (user == null || comment.trim().isEmpty) return;

    final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);

    final newComment = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'authorId': user.id,
      'authorName': user.name,
      'avatarUrl': user.avatarUrl,
      'text': comment.trim(),
      'timestamp': Timestamp.now(),
    };

    // Optional optimistic update
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx != -1) {
      final p = _posts[idx];
      setState(() {
        _posts[idx] = p.copyWith(comments: [
          ...p.comments,
          jsonEncode(
              {...newComment, 'timestamp': DateTime.now().toIso8601String()})
        ]);
      });
    }

    await postRef.update({
      'comments': FieldValue.arrayUnion([newComment])
    }).then((_) {
      // notification
      if (idx != -1) {
        final postAuthor = _posts[idx].authorId;
        if (postAuthor != user.id) {
          FirebaseFirestore.instance.collection('notifications').add({
            'toUserId': postAuthor,
            'fromUserId': user.id,
            'fromUserName': user.name,
            'fromUserAvatar': user.avatarUrl,
            'type': 'comment',
            'postId': postId,
            'status': 'unread',
            'timestamp': FieldValue.serverTimestamp(),
          });
        }
      }
    }).catchError((e) {
      debugPrint('Error adding comment: $e');
      if (idx != -1 && mounted) {
        final p = _posts[idx];
        setState(() {
          _posts[idx] =
              p.copyWith(comments: List<String>.from(p.comments)..removeLast());
        });
      }
    });
  }

  /// Deletes a specific comment from a post.
  Future<void> _deleteComment(
      String postId, Map<String, dynamic> commentData) async {
    await FirebaseFirestore.instance.collection('posts').doc(postId).update({
      'comments': FieldValue.arrayRemove([commentData])
    });
  }

  /// Edits the text of a specific comment on a post using a transaction.
  Future<void> _editComment(
      String postId, Map<String, dynamic> oldComment, String newText) async {
    final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(postRef);
      if (!snapshot.exists) return;

      final data = snapshot.data()!;
      List<dynamic> comments = List.from(data['comments'] ?? []);

      final index = comments.indexWhere((c) => c['id'] == oldComment['id']);
      if (index != -1) {
        // Create updated comment map
        final updatedComment = Map<String, dynamic>.from(comments[index]);
        updatedComment['text'] = newText;

        // Replace in list
        comments[index] = updatedComment;

        transaction.update(postRef, {'comments': comments});
      }
    });
  }

  Future<void> _addStory(Post newStory) async {
    try {
      await FirebaseFirestore.instance
          .collection('stories')
          .add(newStory.toMap());
    } catch (e) {
      debugPrint("Error adding story: $e");
    }
  }

  Future<void> _addPost(Post newPost) async {
    try {
      await FirebaseFirestore.instance.collection('posts').add(newPost.toMap());

      if (newPost.hasStory) {
        // Also persist as a story when user checked the story toggle.
        await _addStory(newPost);
      }

      // FIX: Refresh the feed immediately after posting so the user sees it.
      await _refreshPosts();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Posted successfully!")));
      }
    } catch (e) {
      debugPrint("Error posting: $e");
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Failed to post: $e")));
    }
  }

  Future<void> _refreshPosts() async {
    _lastPostDocument = null;
    _posts.clear();
    // Re-fetch initial posts
    await _fetchPosts();
    _posts.shuffle(); // Shuffle posts on refresh
  }

  Future<String> _getGeminiReply(String message, String persona) async {
    try {
      final model =
          GenerativeModel(model: 'gemini-2.5-flash', apiKey: widget.apiKey);
      final user = _currentUser;
      final userContext = user != null
          ? "You are talking to ${user.name}, who is a ${user.headline.isNotEmpty ? user.headline : 'professional'}."
          : "";
      final prompt =
          'You are $persona. $userContext This is a professional networking platform. '
          'Ensure your response is strictly work-related and professionally tailored to the context. Respond to this message: "$message"';
      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);
      return response.text ?? "Sorry, I can't respond right now.";
    } catch (e) {
      debugPrint('Gemini API Error: $e');
      return "Error connecting to AI service.";
    }
  }

  Future<void> _sendMessage(String conversationId, String text) async {
    if (!conversationId.startsWith("convo_")) {
      await FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .add({
        'text': text,
        'senderId': _currentUser?.id,
        'timestamp': FieldValue.serverTimestamp(),
      });
      await FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .update({
        'lastMessage': text,
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unread': true,
      });
      return;
    }

    if (text.trim().isEmpty) return;
    final conversationIndex =
        _conversations.indexWhere((c) => c['id'] == conversationId);
    if (conversationIndex == -1) return;
    final persona = _conversations[conversationIndex]['persona'] as String;

    setState(() {
      _conversations[conversationIndex]['isTyping'] = true;
      (_conversations[conversationIndex]['messages'] as List).insert(0, {
        'text': text,
        'isSentByMe': true,
        'timestamp': TimeOfDay.now().format(context),
      });
    });

    final reply = await _getGeminiReply(text, persona);

    if (mounted) {
      setState(() {
        _conversations[conversationIndex]['isTyping'] = false;
        (_conversations[conversationIndex]['messages'] as List).insert(0, {
          'text': reply,
          'isSentByMe': false,
          'timestamp': TimeOfDay.now().format(context),
        });
      });
    }
  }

  void _deleteConversation(String conversationId) {
    setState(() {
      _conversations.removeWhere((c) => c['id'] == conversationId);
    });
    if (!conversationId.startsWith("convo_") &&
        !conversationId.startsWith("job_app_")) {
      FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .delete();
    }
  }

  Future<void> _fetchConnections() async {
    final user = _currentUser;
    if (user == null) return;
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(user.id).get();
    setState(() {
      _connections = List<String>.from(doc.data()?['connections'] ?? []);
    });
  }

  @override
  void initState() {
    super.initState();
    _conversations = [
      {
        "id": "convo_devops",
        "sender": "Alex (DevOps Lead)",
        "avatar": "https://api.dicebear.com/8.x/personas/png?seed=AlexDevOps",
        "persona":
            "You are Alex, a DevOps Lead. You ONLY talk about AWS, Docker, Kubernetes.",
        "isTyping": false,
        "unread": true,
        "messages": [
          {
            "text":
                "Hello. We reviewed your profile. How is your experience with Kubernetes clusters?",
            "isSentByMe": false,
            "timestamp": "10:30 AM"
          }
        ]
      },
    ];

    _unreadMessages = _conversations.where((m) => m['unread'] as bool).length;
    _hasNewMessage = _unreadMessages > 0;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureUserInFirestore();
      _setupRealtimeListeners();
      _setupPostAndStoryListeners(); // FIX: Load feed immediately kahit new account
    });
  }

  Future<void> _ensureUserInFirestore() async {
    final user = _currentUser;
    if (user == null) return;

    final userDoc = FirebaseFirestore.instance.collection('users').doc(user.id);
    final docSnapshot = await userDoc.get();

    if (!docSnapshot.exists) {
      // FIX: Generate gender-specific avatar if not set
      final avatarUrl = user.avatarUrl ??
          'https://api.dicebear.com/8.x/avataaars/png?seed=${user.name}&gender=${user.gender.name}';
      await userDoc.set({
        ...user.toMap(),
        'avatarUrl': avatarUrl,
      });
    } else {
      // FIX: Update avatar if null or empty, using gender
      final data = docSnapshot.data()!;
      if (data['avatarUrl'] == null || data['avatarUrl'].isEmpty) {
        final avatarUrl =
            'https://api.dicebear.com/8.x/avataaars/png?seed=${user.name}&gender=${user.gender.name}';
        await userDoc.update({'avatarUrl': avatarUrl});
      }
    }
  }

  void _setupRealtimeListeners() {
    final user = _currentUser;
    if (user != null) {
      // Listen to current user document to update connections real-time
      FirebaseFirestore.instance
          .collection('users')
          .doc(user.id)
          .snapshots()
          .listen((snapshot) {
        if (mounted && snapshot.exists) {
          final data = snapshot.data();
          final connectionsData = data?['connections'];
          final newConnections = connectionsData is List
              ? connectionsData.whereType<String>().toList()
              : <String>[];

          // FIX: Check if connections have actually changed to prevent unnecessary reloads.
          // Then, use setState to ensure the UI knows about the change before rebuilding listeners.
          if (newConnections.length != _connections.length) {
            setState(() {
              _connections = newConnections;
              _setupPostAndStoryListeners();
            });
          }
        }
      });

      FirebaseFirestore.instance
          .collection('notifications')
          .where('toUserId', isEqualTo: user.id)
          .where('status', whereIn: [
            'pending',
            'unread'
          ]) // CHANGED: Fetch accepted notifs too
          .snapshots()
          .listen((snapshot) {
            _notifications = snapshot.docs;
            _unreadNotifications = snapshot.docs.length;
            _hasNewNotification = snapshot.docs.isNotEmpty;
            if (mounted) setState(() {});
          });

      FirebaseFirestore.instance
          .collection('conversations')
          .where('participants', arrayContains: user.id)
          .snapshots()
          .listen((snapshot) {
        for (var doc in snapshot.docs) {
          final data = doc.data();
          final otherUserName = data['names'] != null
              ? (data['names'] as List)
                  .firstWhere((n) => n != user.name, orElse: () => 'User')
              : 'Connection';

          final convoId = doc.id;
          final index = _conversations.indexWhere((c) => c['id'] == convoId);

          final dynamic lastMsgRaw = data['lastMessage'];
          String lastMsg;
          if (lastMsgRaw is String) {
            lastMsg = lastMsgRaw;
          } else if (lastMsgRaw is Map) {
            lastMsg = lastMsgRaw['text']?.toString() ?? jsonEncode(lastMsgRaw);
          } else {
            lastMsg = "Start a conversation";
          }

          final newConvo = {
            "id": convoId,
            "sender": otherUserName,
            "avatar":
                "https://api.dicebear.com/8.x/initials/png?seed=$otherUserName",
            "persona": "real_user",
            "isTyping": false,
            "unread": data['unread'] ?? false,
            "messages": [
              {"text": lastMsg, "isSentByMe": false, "timestamp": "Now"}
            ]
          };

          setState(() {
            if (index != -1) {
              _conversations[index]['messages'] = newConvo['messages'];
              _conversations[index]['unread'] = newConvo['unread'];
            } else {
              _conversations.insert(0, newConvo);
            }
          });
        }
      });
    }
  }

  Future<void> _setupPostAndStoryListeners() async {
    if (_currentUser == null) return;

    // 1. Linisin ang mga lumang subscription para walang memory leak
    _postsSubscription?.cancel();
    _storiesSubscription?.cancel();
    _myStoriesSubscription?.cancel();

    _lastPostDocument = null;

    // 2. Listener para sa SARILI mong stories
    _myStoriesSubscription = FirebaseFirestore.instance
        .collection('stories')
        .where('authorId', isEqualTo: _currentUser!.id)
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        final twentyFourHoursAgo =
            DateTime.now().subtract(const Duration(days: 1));
        final loadedStories = snapshot.docs
            .map((doc) => _safePostFromDoc(doc))
            .where((story) => story.timestamp.isAfter(twentyFourHoursAgo))
            .toList();

        loadedStories.sort((a, b) => b.timestamp.compareTo(a.timestamp));

        setState(() {
          _myStories.clear();
          _myStories.addAll(loadedStories);
        });
      }
    });

    // 3. Real-time listener for posts
    final feedUserIds = (_connections.isNotEmpty)
        ? [..._connections, _currentUser!.id]
        : [_currentUser!.id];
    if (feedUserIds.isNotEmpty) {
      _postsSubscription = FirebaseFirestore.instance
          .collection('posts')
          .where('authorId', whereIn: feedUserIds.take(10).toList())
          .orderBy('timestamp', descending: true)
          .snapshots()
          .listen((snapshot) {
        final loaded =
            snapshot.docs.map((doc) => _safePostFromDoc(doc)).toList();
        if (mounted) {
          setState(() {
            _posts.clear();
            _posts.addAll(loaded);
            _isLoadingFeed = false;
          });
        }
      }, onError: (e) => debugPrint('Post listener error: $e'));
    }

    // 4. Listener para sa stories ng CONNECTIONS mo
    if (_connections.isNotEmpty) {
      _storiesSubscription = FirebaseFirestore.instance
          .collection('stories')
          .where('authorId', whereIn: _connections.take(10).toList())
          .snapshots()
          .listen(
        (snapshot) {
          if (mounted) {
            final twentyFourHoursAgo =
                DateTime.now().subtract(const Duration(days: 1));
            final recentStories = snapshot.docs
                .map((doc) => _safePostFromDoc(doc))
                .where((story) => story.timestamp.isAfter(twentyFourHoursAgo))
                .toList();

            recentStories.sort((a, b) => b.timestamp.compareTo(a.timestamp));
            setState(() {
              _stories.clear();
              _stories.addAll(recentStories);
            });
          }
        },
        onError: (e) {
          debugPrint("Story Listen Error: $e");
        },
      );
    } else {
      if (_stories.isNotEmpty) {
        setState(() {
          _stories.clear();
        });
      }
    }
  } // <--- Dulo ng buong method

  Future<void> _fetchPosts({bool loadMore = false}) async {
    if (_isFetchingMore) return;

    final user = _currentUser;
    if (user == null) return;

    setState(() {
      if (loadMore) {
        _isFetchingMore = true;
      } else {
        _isLoadingFeed = true;
      }
    });

    final feedUserIds =
        (_connections.isNotEmpty) ? [..._connections, user.id] : [user.id];

    if (feedUserIds.isEmpty) {
      setState(() {
        _isLoadingFeed = false;
        _isFetchingMore = false;
      });
      return;
    }

    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection('posts')
        .where('authorId', whereIn: feedUserIds.take(10).toList())
        .orderBy('timestamp', descending: true)
        .limit(10);

    if (loadMore && _lastPostDocument != null) {
      query = query.startAfterDocument(_lastPostDocument!);
    }

    try {
      final snapshot = await query.get();

      if (snapshot.docs.isNotEmpty) {
        _lastPostDocument = snapshot.docs.last;
        final newPosts = snapshot.docs
            .map((doc) => _safePostFromDoc(doc)) // FIX: Use safe parser
            .toList();

        if (mounted) {
          setState(() {
            if (loadMore) {
              _posts.addAll(newPosts);
            } else {
              _posts.clear();
              _posts.addAll(newPosts);
            }
          });
        }
      }
    } on FirebaseException catch (e) {
      debugPrint("Error fetching posts: $e");
      if (e.code == 'failed-precondition') {
        debugPrint(
            "========================================================================");
        debugPrint(
            "FIRESTORE INDEX MISSING! This is why loading is slow/failing.");
        debugPrint(
            "To fix this, go to your Firebase console. Find the error message in the logs that looks like:");
        debugPrint(
            "'FAILED_PRECONDITION: The query requires an index. You can create it here: https://...'");
        debugPrint(
            "CLICK THE LINK in that error message to create the index automatically. The app will then work correctly.");
        debugPrint(
            "========================================================================");

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  "Database Index Missing. Check Debug Console for the link."),
              backgroundColor: Colors.red));
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFeed = false;
          _isFetchingMore = false;
        });
      }
    }
  }

  // HELPER: Safely parses Post from Firestore to prevent crashes with Maps/Strings mismatch
  Post _safePostFromDoc(DocumentSnapshot doc) {
    // FIX: Mas safe na pag-cast ng data
    final rawData = doc.data();
    final data = rawData != null
        ? Map<String, dynamic>.from(rawData as Map)
        : <String, dynamic>{};

    // FIX: Pass currentUserId so Post model knows if I liked it
    return Post.fromMap(data, doc.id, currentUserId: _currentUser?.id ?? '');
  }

  @override
  void dispose() {
    // Clean up listeners when widget is closed
    _postsSubscription?.cancel();
    _storiesSubscription?.cancel();
    _myStoriesSubscription?.cancel();
    super.dispose();
  }

  void _handleJobApplication(
      String jobTitle, String company, String recruiterName) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            "Successfully applied! Wait for further notifications that will be sent to you."),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
      ),
    );

    final String convoId =
        "job_app_${company.replaceAll(' ', '').toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}";

    final newConvo = {
      "id": convoId,
      "sender": "$recruiterName ($company)",
      "avatar":
          "https://api.dicebear.com/8.x/avataaars/png?seed=$recruiterName",
      "persona":
          "You are $recruiterName, a Talent Acquisition Specialist at $company. Respond to the candidate's application.",
      "isTyping": false,
      "unread": true,
      "messages": [
        {
          "text":
              "Hello! I'm $recruiterName from $company. We've received your application for the $jobTitle role.",
          "isSentByMe": false,
          "timestamp": "Just now"
        }
      ]
    };

    setState(() {
      _conversations.insert(0, newConvo);
      _unreadMessages++;
      _hasNewMessage = true;
    });
  }

  void _onDrawerNavigate(int index) {
    setState(() {
      _currentIndex = index;
      if (index == 2) {
        for (var convo in _conversations) {
          convo['unread'] = false;
        }
        _unreadMessages = 0;
        _hasNewMessage = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () {
            _refreshPosts();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Refreshing feed..."),
                duration: Duration(milliseconds: 500),
              ),
            );
          },
          child: const Text("LinkedOut"),
        ),
        // Automatic na lalabas ang Burger Button kapag inalis ang custom leading habang may Drawer
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _hasNewNotification = false;
                _unreadNotifications = 0;
              });
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          const NotificationsPage())); // Removed args
            },
            icon: Icon(_hasNewNotification
                ? Icons.notifications_active
                : Icons.notifications_outlined),
          ),
        ],
      ),
      drawer: AppDrawer(onNavigate: _onDrawerNavigate),
      body: _buildBody(),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) =>
                      CreatePostDialog(onPostCreated: _addPost),
                );
              },
              shape: const CircleBorder(),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildBody() {
    switch (_currentIndex) {
      case 0:
        return HomePage(
          posts: _posts,
          stories: _stories,
          myStories: _myStories,
          viewedStoryIds: _viewedStoryIds,
          isLoading: _isLoadingFeed,
          onAddStory: _addStory,
          onViewStory: (userStories) {
            for (var s in userStories) {
              _markStoryAsViewed(s.id);
              _recordStoryView(s.id);
            }
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => StoryViewPage(
                        stories: userStories,
                        onDelete: (id) => _deleteStory(id))));
          },
          onLike: _handleLike,
          onComment: _handleComment,
          onRefresh: _refreshPosts,
          onLoadMore: () => _fetchPosts(loadMore: true),
          isLoadingMore: _isFetchingMore,
        );
      case 1:
        return NetworkPage(onSendMessage: _sendMessage);
      case 2:
        return MessagesPage(
            conversations: _conversations,
            onSendMessage: _sendMessage,
            onDeleteConversation: _deleteConversation);
      case 3:
        return JobsPage(
            onApply: _handleJobApplication,
            onGoHome: () => setState(() => _currentIndex = 0));
      case 4:
        return ProfilePage(onGoToHome: () => setState(() => _currentIndex = 0));
      default:
        return const Center(child: Text("Feature in development"));
    }
  }
}
