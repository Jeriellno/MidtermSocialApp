// features/feed/post_card.dart
import 'dart:convert'; // Added for jsonDecode
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:linkedout_v2/models/post_model.dart';

class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback onLike;
  final Function(String) onComment;
  final VoidCallback onShare;
  final VoidCallback? onEdit;
  final VoidCallback? onProfileTap;

  const PostCard({
    super.key,
    required this.post,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    this.onEdit,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      color: Theme.of(context).cardColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: onProfileTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundImage: NetworkImage(post.avatarUrl),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  post.authorName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  post.headline,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: onEdit),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Content
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(post.content),
            ),
            const SizedBox(height: 12),
            // Media Attachment
            if (post.mediaType != MediaType.none && post.attachmentUrl != null)
              _buildMediaAttachment(context),

            const Divider(),
            // Stats
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("${post.likes} likes",
                      style: Theme.of(context).textTheme.bodySmall),
                  Text("${post.comments.length} comments",
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Comments list (if any)
            if (post.comments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: post.comments.map((c) {
                    // FIX #4: Handle Map comments safely
                    String text = c.toString();
                    String author = '';

                    // Try to parse JSON string if possible
                    if (c.trim().startsWith('{')) {
                      try {
                        final map = jsonDecode(c);
                        text = map['text'] ?? '';
                        author = map['authorName'] ?? 'User';
                      } catch (_) {
                        // Not a valid JSON, fallback to plain text
                        text = c;
                      }
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: RichText(
                        text: TextSpan(
                          style: Theme.of(context).textTheme.bodySmall,
                          children: [
                            if (author.isNotEmpty)
                              TextSpan(
                                  text: "$author: ",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            TextSpan(text: text),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            const Divider(),
            // Action Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ActionButton(
                    icon:
                        post.isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                    label: "Like",
                    color: post.isLiked ? Colors.blue : null,
                    onTap: onLike,
                  ),
                  _ActionButton(
                    icon: Icons.comment_outlined,
                    label: "Comment",
                    onTap: () => _showCommentDialog(context),
                  ),
                  _ActionButton(
                    icon: Icons.share_outlined,
                    label: "Share",
                    onTap: onShare,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaAttachment(BuildContext context) {
    if (post.mediaType == MediaType.image) {
      return Image.network(
        post.attachmentUrl!,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Center(child: Icon(Icons.broken_image, size: 50)),
      );
    } else if (post.mediaType == MediaType.video) {
      return PostVideoAttachment(url: post.attachmentUrl!);
    }
    return const SizedBox.shrink();
  }

  void _showCommentDialog(BuildContext context) {
    final TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Add a comment"),
        content: SizedBox(
          // FIX: Giving a fixed width prevents the IntrinsicWidth crash
          width: MediaQuery.of(context).size.width * 0.8,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: "Type your thoughts...",
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                onComment(controller.text);
                Navigator.pop(context);
              }
            },
            child: const Text("Post"),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Column(
          children: [
            Icon(icon, color: color ?? Colors.grey[600]),
            Text(label, style: TextStyle(color: color ?? Colors.grey[600])),
          ],
        ),
      ),
    );
  }
}

class PostVideoAttachment extends StatefulWidget {
  final String url;

  const PostVideoAttachment({super.key, required this.url});

  @override
  State<PostVideoAttachment> createState() => _PostVideoAttachmentState();
}

class _PostVideoAttachmentState extends State<PostVideoAttachment> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isYoutube = false;

  @override
  void initState() {
    super.initState();
    if (_isYoutubeUrl(widget.url)) {
      _isYoutube = true;
      _isInitialized = true;
    } else {
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..initialize().then((_) {
          setState(() {
            _isInitialized = true;
          });
        });
    }
  }

  bool _isYoutubeUrl(String url) {
    return RegExp(
            r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})')
        .hasMatch(url);
  }

  String _getYoutubeThumbnail(String url) {
    final regExp = RegExp(
        r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})');
    final match = regExp.firstMatch(url);
    final id = match?.group(1);
    if (id != null) return 'https://img.youtube.com/vi/$id/0.jpg';
    return '';
  }

  Future<void> _openExternalVideoUrl() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) return;

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open video link.')),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return Container(
        height: 200,
        width: double.infinity,
        color: Colors.black12,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_isYoutube) {
      return InkWell(
        onTap: _openExternalVideoUrl,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.network(
              _getYoutubeThumbnail(widget.url),
              width: double.infinity,
              fit: BoxFit.cover,
              height: 200,
              errorBuilder: (c, e, s) =>
                  Container(color: Colors.black12, height: 200),
            ),
            const Icon(Icons.play_circle_fill, color: Colors.red, size: 64),
          ],
        ),
      );
    }

    return Stack(
      children: [
        AspectRatio(
          aspectRatio: _controller!.value.aspectRatio,
          child: VideoPlayer(_controller!),
        ),
        Positioned.fill(
          child: InkWell(
            onTap: () {
              setState(() {
                _controller!.value.isPlaying
                    ? _controller!.pause()
                    : _controller!.play();
              });
            },
            child: Center(
              child: Icon(
                _controller!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
