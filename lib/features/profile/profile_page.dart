// features/profile/profile_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:linkedout_v2/features/auth/auth.dart';
import 'package:linkedout_v2/features/feed/post_card.dart';
import 'package:linkedout_v2/models/post_model.dart';
import 'package:linkedout_v2/models/user_model.dart';

class ProfilePage extends StatefulWidget {
  final String? userId; // Added to support viewing other profiles
  final User? userPreview; // Fallback user data for dummy posts
  final VoidCallback? onGoToHome;
  const ProfilePage(
      {super.key, this.userId, this.userPreview, this.onGoToHome});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  User? _viewedUser;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchUserAndIncrementViews();
  }

  Future<void> _fetchUserAndIncrementViews() async {
    // If no userId passed, we are viewing the current logged-in user
    if (widget.userId == null) return;

    setState(() => _isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();

      if (doc.exists && doc.data() != null) {
        setState(() {
          _viewedUser = User.fromMap(doc.data()!, doc.id);
        });

        // Increment view count if viewing someone else
        final currentUser = context.read<AuthProvider>().currentUser;
        if (currentUser != null && currentUser.id != widget.userId) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.userId)
              .update({'profileViews': FieldValue.increment(1)});
        }
      }
    } catch (e) {
      debugPrint("Error fetching user profile: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Kinukuha ang logged-in user mula sa AuthProvider session
    final auth = context.watch<AuthProvider>();

    // Determine which user to display
    final User? user = widget.userId == null
        ? auth.currentUser
        : (_viewedUser ?? widget.userPreview);
    final bool isMe =
        widget.userId == null || (auth.currentUser?.id == widget.userId);

    if (_isLoading && user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Profile'),
        ),
        body: const Center(
            child: Text(
          'User not found',
        )),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (isMe)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EditProfilePage(user: user),
                  ),
                );
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchUserAndIncrementViews,
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('posts')
              .where('authorName', isEqualTo: user.name)
              .snapshots(),
          builder: (context, snapshot) {
            final List<Post> myPosts = snapshot.hasData
                ? snapshot.data!.docs
                    .map((doc) => Post.fromMap(
                        doc.data() as Map<String, dynamic>, doc.id,
                        currentUserId: auth.currentUser?.id ?? ''))
                    .toList()
                : [];

            // Sort by timestamp descending (newest first)
            myPosts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Section: Registered Name & Email
                  _HeaderSection(user: user),
                  const SizedBox(height: 24),

                  // About Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _AboutSection(user: user),
                  ),
                  const SizedBox(height: 16),

                  // Analytics Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _AnalyticsSection(
                        postCount: myPosts.length, userId: user.id),
                  ),
                  const SizedBox(height: 16),

                  // Activity/Posts Section
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _ActivitySection(
                        user: user,
                        posts: myPosts,
                        onGoToHome: widget.onGoToHome,
                        isMe: isMe,
                      )),
                  const SizedBox(height: 16),

                  // Experience Section
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _ExperienceSection(user: user)),
                  const SizedBox(height: 16),

                  // Education & Skills
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _EducationSection(user: user)),
                  const SizedBox(height: 16),
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: _SkillsSection(user: user)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// Edit Profile Page
class EditProfilePage extends StatefulWidget {
  final User user;
  const EditProfilePage({super.key, required this.user});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _headlineController;
  late TextEditingController _locationController;
  late TextEditingController _industryController;
  late TextEditingController _aboutController;
  late TextEditingController _experienceController;
  late TextEditingController _educationController;
  late TextEditingController _skillsController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _headlineController = TextEditingController(text: widget.user.headline);
    _locationController = TextEditingController(text: widget.user.location);
    _industryController = TextEditingController(text: widget.user.industry);
    _aboutController = TextEditingController(text: widget.user.about);
    _experienceController = TextEditingController(text: widget.user.experience);
    _educationController = TextEditingController(text: widget.user.education);
    _skillsController = TextEditingController(text: widget.user.skills);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _headlineController.dispose();
    _locationController.dispose();
    _industryController.dispose();
    _aboutController.dispose();
    _experienceController.dispose();
    _educationController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final auth = context.read<AuthProvider>();
    final currentUser = auth.currentUser;

    if (currentUser != null) {
      try {
        final newName = _nameController.text.trim();
        final String avatarStyle =
            currentUser.gender == Gender.male ? 'adventurer' : 'lorelei';
        final updatedUser = currentUser.copyWith(
          name: newName,
          headline: _headlineController.text.trim(),
          location: _locationController.text.trim(),
          industry: _industryController.text.trim(),
          about: _aboutController.text.trim(),
          experience: _experienceController.text.trim(),
          education: _educationController.text.trim(),
          skills: _skillsController.text.trim(),
          avatarUrl:
              "https://api.dicebear.com/8.x/$avatarStyle/png?seed=${newName.replaceAll(' ', '')}&backgroundColor=ffffff&c=${DateTime.now().millisecondsSinceEpoch}",
        );

        await auth.updateUser(updatedUser);

        if (context.mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated successfully!')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save profile: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    } else {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Basic Info',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _headlineController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Headline',
                  hintText: 'e.g., Flutter Developer',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'e.g., Manila, Philippines',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _industryController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Industry',
                  hintText: 'e.g., Software Development',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _aboutController,
                textInputAction: TextInputAction.newline,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'About',
                  hintText: 'Tell us about yourself',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _experienceController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Experience',
                  hintText: 'e.g., Software Developer at Company',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _educationController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Education',
                  hintText: 'e.g., BS in Information Technology',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _skillsController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Skills',
                  hintText: 'e.g., Flutter, Dart, Python',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveProfile,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: Text(_isSaving ? 'Saving...' : 'Save Profile'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Sub-widgets para sa maayos na UI flow
class _HeaderSection extends StatelessWidget {
  final User user;
  const _HeaderSection({required this.user});

  @override
  Widget build(BuildContext context) {
    // Generate avatar based on gender and name if not set
    final String avatarStyle =
        user.gender == Gender.male ? 'adventurer' : 'lorelei';
    final String displayAvatar = user.avatarUrl != null &&
            user.avatarUrl!.isNotEmpty
        ? user.avatarUrl!
        : "https://api.dicebear.com/8.x/$avatarStyle/png?seed=${user.name.replaceAll(' ', '')}&backgroundColor=ffffff";

    return Row(
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: Theme.of(context).primaryColor,
          backgroundImage: NetworkImage(displayAvatar),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.name,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              Text(user.headline.isEmpty ? "IT Student" : user.headline),
              const SizedBox(height: 2),
              Row(
                children: [
                  Text(
                      user.location.isEmpty
                          ? "Location not set"
                          : user.location,
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  const Text(" • ",
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                  Text(
                      user.gender.toString().split('.').last.replaceFirstMapped(
                          RegExp(r'^\w'),
                          (match) => match.group(0)!.toUpperCase()),
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: const Text('Open to Work',
                    style: TextStyle(
                        color: Colors.green, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutSection extends StatelessWidget {
  final User user;
  const _AboutSection({required this.user});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('About',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(user.about.isEmpty ? "No bio provided yet." : user.about),
      ],
    );
  }
}

class _AnalyticsSection extends StatelessWidget {
  final int postCount;
  final String userId;
  const _AnalyticsSection({required this.postCount, required this.userId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .snapshots(),
      builder: (context, snapshot) {
        int views = 0;
        int connectionCount = 0;
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          views = data?['profileViews'] ?? 0;
          final connections = data?['connections'];
          if (connections is List) {
            connectionCount = connections.length;
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Analytics',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('$connectionCount connections',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor)),
            const SizedBox(height: 4),
            Text('$postCount posts posted',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('$views profile views',
                style: const TextStyle(color: Colors.grey)),
          ],
        );
      },
    );
  }
}

class _ActivitySection extends StatelessWidget {
  final User user;
  final List<Post> posts;
  final VoidCallback? onGoToHome;
  final bool isMe;

  const _ActivitySection(
      {required this.user,
      required this.posts,
      this.onGoToHome,
      required this.isMe});

  void _showEditPostDialog(BuildContext context, Post post) {
    final contentController = TextEditingController(text: post.content);
    final mediaController =
        TextEditingController(text: post.attachmentUrl ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Post"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: contentController,
              decoration: const InputDecoration(
                  labelText: "Caption", border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: mediaController,
              decoration: const InputDecoration(
                  labelText: "Photo/Video URL", border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("Delete Post"),
                  content: const Text(
                      "Are you sure you want to delete this post? This cannot be undone."),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text("Cancel"),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text("Delete"),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await FirebaseFirestore.instance
                    .collection('posts')
                    .doc(post.id)
                    .delete();

                // FIX: Isang beses lang dapat mag-pop dito para isara ang "Edit Post" dialog.
                // Yung confirmation dialog ay na-pop na sa taas (Navigator.pop(context, true)).
                if (context.mounted) {
                  Navigator.pop(context); // Close the Edit Dialog only
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Post deleted successfully.")),
                  );
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('posts')
                  .doc(post.id)
                  .update({
                'content': contentController.text,
                'attachmentUrl': mediaController.text.isNotEmpty
                    ? mediaController.text
                    : null,
              });
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isMe ? 'My Posts' : "${user.name.split(' ')[0]}'s Posts",
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (posts.isEmpty)
          const Text("You haven't posted anything yet.",
              style: TextStyle(color: Colors.grey))
        else
          ...posts.map((post) => PostCard(
                post: post,
                onLike: () {}, // No-op in profile
                onComment: (_) {}, // No-op in profile
                onShare: () {}, // No-op in profile
                onEdit: isMe ? () => _showEditPostDialog(context, post) : null,
                onProfileTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ProfilePage(
                        userId: post.authorId,
                        userPreview:
                            user, // Reuse current user details as preview
                      ),
                    ),
                  );
                },
              )),
        const Divider(),
        if (isMe)
          Center(
            child: TextButton(
              onPressed: onGoToHome,
              child: const Text("Show all posts"),
            ),
          )
      ],
    );
  }
}

class _ExperienceSection extends StatelessWidget {
  final User user;
  const _ExperienceSection({required this.user});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Experience',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.business_center),
          title: Text(user.experience.isEmpty
              ? "Add your experience"
              : user.experience),
          subtitle: const Text('Tap edit to update'),
        ),
      ],
    );
  }
}

class _EducationSection extends StatelessWidget {
  final User user;
  const _EducationSection({required this.user});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Education',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.school),
          title: Text(
              user.education.isEmpty ? "Add your education" : user.education),
          subtitle: const Text('Tap edit to update'),
        ),
      ],
    );
  }
}

class _SkillsSection extends StatelessWidget {
  final User user;
  const _SkillsSection({required this.user});

  @override
  Widget build(BuildContext context) {
    // Parse skills from string to list
    List<String> skillsList = [];
    if (user.skills.isNotEmpty) {
      skillsList = user.skills.split(',').map((s) => s.trim()).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Skills',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (skillsList.isEmpty)
          const Text('No skills added yet',
              style: TextStyle(color: Colors.grey))
        else
          Wrap(
            spacing: 8,
            children: skillsList
                .where((s) => s.isNotEmpty)
                .map((s) => Chip(label: Text(s)))
                .toList(),
          ),
      ],
    );
  }
}
