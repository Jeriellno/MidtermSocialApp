import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:video_player/video_player.dart';
import 'package:linkedout_v2/models/post_model.dart';
import 'package:provider/provider.dart';

class StoryViewPage extends StatefulWidget {
  final List<Post> stories;
  final int initialIndex;
  final Function(String) onDelete;

  const StoryViewPage({
    super.key,
    required this.stories,
    required this.onDelete,
    this.initialIndex = 0,
  });

  @override
  State<StoryViewPage> createState() => _StoryViewPageState();
}

class _StoryViewPageState extends State<StoryViewPage> {
  late int _currentIndex;
  double _progress = 0.0;
  Timer? _timer;
  final int _durationSeconds = 5;
  bool _isVideoInitialized = false;
  VideoPlayerController? _videoController;

  Post get _currentStory => widget.stories[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _initializeVideo();
    _startTimer();
  }

  Future<void> _initializeVideo() async {
    if (_currentStory.mediaType == MediaType.video &&
        _currentStory.attachmentUrl != null) {
      _videoController = VideoPlayerController.networkUrl(
          Uri.parse(_currentStory.attachmentUrl!));
      await _videoController!.initialize().then((_) {
        // Ensure the first frame is shown after the video is initialized, even before the play button has been pressed.
        setState(() {
          _videoController!.setLooping(true);
          _isVideoInitialized = true;
          _videoController!.play(); // Start playing automatically
        });
      }).catchError((error) {
        print("Error initializing video: $error");
        // Handle the error, e.g., show a message to the user
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _progress = 0.0;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) return;
      setState(() {
        _progress += 0.05 / _durationSeconds;
        if (_progress >= 1.0) {
          _timer?.cancel();
          if (_videoController != null && _videoController!.value.isPlaying) {
            _videoController?.pause();
          }
          _onNext();
        }
      });
    });
  }

  void _onNext() {
    if (_currentIndex < widget.stories.length - 1) {
      _timer?.cancel();
      _videoController?.pause();
      _videoController?.dispose();
      _videoController = null;
      setState(() {
        _currentIndex++;
        _progress = 0.0;
        _isVideoInitialized = false;
      });
      _initializeVideo().then((_) => _startTimer());
    } else {
      Navigator.pop(context);
    }
  }

  void _onPrevious() {
    if (_currentIndex > 0) {
      _timer?.cancel();
      _videoController?.pause();
      _videoController?.dispose();
      _videoController = null;
      setState(() {
        _currentIndex--;
        _progress = 0.0;
        _isVideoInitialized = false;
      });
      _initializeVideo().then((_) => _startTimer());
    } else {
      setState(() {
        _progress = 0.0;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  void _showViewersList(List<dynamic> viewerIds) {
    _timer?.cancel(); // Pause playback
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 400,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Viewers",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<QuerySnapshot>(
                  future: FirebaseFirestore.instance
                      .collection('users')
                      .where(FieldPath.documentId,
                          whereIn: viewerIds.take(10).toList())
                      .get(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final users = snapshot.data!.docs;
                    if (users.isEmpty) {
                      return const Center(
                          child: Text("No viewer details found."));
                    }
                    return ListView.builder(
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final data =
                            users[index].data() as Map<String, dynamic>;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage:
                                NetworkImage(data['avatarUrl'] ?? ''),
                          ),
                          title: Text(data['name'] ?? 'User'),
                          subtitle: Text(data['headline'] ?? ''),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ).then((_) {
      if (mounted) _startTimer(); // Resume playback
    });
  }

  void _seekToRelativePosition(double value) {
    if (_videoController != null && _isVideoInitialized) {
      final Duration position = _videoController!.value.duration * value;
      _videoController!.seekTo(position);
      _videoController!.play();
    }
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return "--:--";
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  bool get _isVideoLoading {
    return _videoController?.value.isInitialized != true;
  }

  @override
  Widget build(BuildContext context) {
    // FIX: Wag mag Navigator.pop dito. Bawal yun sa build method.
    // Return lang ng empty box, yung delete button logic ang bahalang magsara.
    if (widget.stories.isEmpty) {
      return const SizedBox();
    }

    final story = _currentStory;
    final currentUser = context.read<AuthProvider>().currentUser;
    final isOwner = currentUser?.id == story.authorId;
    final hasMedia =
        story.mediaType != MediaType.none && story.attachmentUrl != null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (details) {
            final width = MediaQuery.of(context).size.width;
            if (details.globalPosition.dx < width / 3) {
              _onPrevious();
            } else {
              _onNext();
            }
          },
          onLongPressStart: (_) => _timer?.cancel(),
          onLongPressEnd: (_) => _startTimer(),
          child: Stack(
            children: [
              Center(
                child: () {
                  if (story.mediaType == MediaType.image &&
                      story.attachmentUrl != null) {
                    return Image.network(
                      story.attachmentUrl!,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const CircularProgressIndicator(
                            color: Colors.white);
                      },
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image,
                        color: Colors.white,
                        size: 50,
                      ),
                    );
                  } else if (story.mediaType == MediaType.video &&
                      story.attachmentUrl != null) {
                    if (!_isVideoLoading &&
                        _videoController != null &&
                        _videoController!.value.isInitialized) {
                      return AspectRatio(
                        aspectRatio: _videoController!.value.aspectRatio,
                        child: VideoPlayer(_videoController!),
                      );
                    } else {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    }
                  } else if (story.content.isNotEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      color: Theme.of(context).primaryColor,
                      alignment: Alignment.center,
                      child: Text(
                        story.content,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold),
                      ),
                    );
                  }
                  return const Icon(
                    Icons.broken_image,
                    color: Colors.white,
                    size: 50,
                  );
                }(),
              ),
              if (hasMedia && story.content.isNotEmpty)
                Positioned(
                  bottom: 40,
                  left: 20,
                  right: 20,
                  child: Text(
                    story.content,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Column(
                  children: [
                    Row(
                      children: List.generate(widget.stories.length, (index) {
                        return Expanded(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 2.0),
                            child: LinearProgressIndicator(
                              value: index < _currentIndex
                                  ? 1.0
                                  : (index == _currentIndex ? _progress : 0.0),
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundImage: story.avatarUrl.isNotEmpty
                              ? NetworkImage(story.avatarUrl)
                              : null,
                          child: story.avatarUrl.isEmpty
                              ? const Icon(Icons.person,
                                  color: Colors.white, size: 16)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          story.authorName,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "${DateTime.now().difference(story.timestamp).inHours}h",
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Visibility(
                visible: _currentStory.mediaType == MediaType.video &&
                    _isVideoInitialized,
                child: Positioned(
                  bottom: 50,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(_videoController!.value.position),
                        style: const TextStyle(color: Colors.white),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        activeColor: Colors.white,
                        inactiveColor: Colors.white54,
                        value: _videoController!.value.duration.inSeconds == 0.0
                            ? 0.0
                            : _videoController!.value.position.inSeconds /
                                _videoController!.value.duration.inSeconds,
                        onChanged: (value) {
                          _timer?.cancel(); // Pause timer while seeking
                          setState(() {
                            _seekToRelativePosition(value);
                          });
                        },
                        onChangeEnd: (value) => _startTimer(), // Resume timer
                      ),
                      Text(
                        _formatDuration(_videoController!.value.duration),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),

              // FIX #3: Show viewers list if Owner

              Positioned(
                bottom: 20,
                left: 20,
                child: isOwner
                    ? StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('stories')
                            .doc(story.id)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const SizedBox.shrink();
                          final data =
                              snapshot.data!.data() as Map<String, dynamic>?;
                          final viewers = List.from(data?['viewers'] ?? []);

                          if (viewers.isEmpty) return const SizedBox.shrink();

                          return GestureDetector(
                            onTap: () => _showViewersList(viewers),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.remove_red_eye,
                                      color: Colors.white, size: 16),
                                  const SizedBox(width: 6),
                                  Text("${viewers.length} views",
                                      style:
                                          const TextStyle(color: Colors.white)),
                                ],
                              ),
                            ),
                          );
                        },
                      )
                    : Container(),
              ),

              // Controls (Delete / Close)
              Positioned(
                top: 30,
                right: 10,
                child: Row(
                  children: [
                    if (isOwner)
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.white),
                        onPressed: () {
                          _timer?.cancel();
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text("Delete Story?"),
                              content: const Text("This cannot be undone."),
                              actions: [
                                TextButton(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _startTimer(); // FIX: Resume timer on cancel
                                    },
                                    child: const Text("Cancel")),
                                TextButton(
                                    onPressed: () {
                                      Navigator.pop(
                                          context); // Close Alert Dialog
                                      widget.onDelete(story.id);

                                      // Kung ito na lang ang natitirang story, isara na ang page
                                      if (widget.stories.length == 1) {
                                        Navigator.pop(
                                            context); // Close Story Page
                                        return;
                                      }

                                      // Kung may iba pa, alisin lang sa listahan at ituloy
                                      setState(() {
                                        widget.stories.removeAt(_currentIndex);
                                        // Adjust index if we deleted the last one
                                        if (_currentIndex >=
                                            widget.stories.length) {
                                          _currentIndex =
                                              widget.stories.length - 1;
                                        }
                                        _progress = 0.0; // Reset progress bar
                                      });
                                      _startTimer(); // Resume timer for next/prev story
                                    },
                                    child: const Text("Delete",
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () {
                        _timer?.cancel();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
