import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../app/theme.dart';
import '../../models/post_model.dart';
import '../../models/story_model.dart';
import '../../models/notification_model.dart' as notif_model;
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/post_service.dart';
import '../../services/story_service.dart';
import '../../services/admin_service.dart';

final _postService = PostService();
final _storyService = StoryService();
final _adminService = AdminService();

final postsProvider = StreamProvider<List<PostModel>>((ref) {
  final authState = ref.watch(authProvider);
  // Only query when fully authenticated (token is ready)
  if (authState.status != AuthStatus.authenticated) {
    return const Stream.empty();
  }
  return _postService.postsStream();
});

final storiesProvider = StreamProvider<List<StoryModel>>((ref) {
  final authState = ref.watch(authProvider);
  if (authState.status != AuthStatus.authenticated) {
    return const Stream.empty();
  }
  return _storyService.storiesStream();
});

// ─────────────────────────────────────────────────────────────────────────────
// FEED SCREEN — same for ALL users (student, alumni, admin)
// Admin sees: + post button, + story button, delete buttons
// Others see: feed + stories (read only)
// ─────────────────────────────────────────────────────────────────────────────
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final postsAsync = ref.watch(postsProvider);
    final storiesAsync = ref.watch(storiesProvider);
    final isAdmin = user?.isAdmin == true;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'GradBridge',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined,
                color: AppColors.textPrimary),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const AppNotificationsScreen()),
            ),
          ),
          // Only admin sees the post button
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.add_box_outlined,
                  color: AppColors.textPrimary),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CreatePostScreen(author: user!),
                ),
              ),
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // ── Stories section — visible to ALL ──────────────────────
          SliverToBoxAdapter(
            child: storiesAsync.when(
              loading: () => const SizedBox(height: 108),
              error: (_, __) => const SizedBox.shrink(),
              data: (stories) => _StoriesRow(
                stories: stories,
                currentUser: user,
                isAdmin: isAdmin,
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: Divider(height: 1, color: AppColors.border),
          ),

          // ── Posts section — visible to ALL ────────────────────────
          postsAsync.when(
            loading: () => const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary),
              ),
            ),
            error: (e, _) => SliverFillRemaining(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 72, height: 72,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(Icons.lock_outline_rounded,
                            color: AppColors.primary, size: 36),
                      ),
                      const SizedBox(height: 20),
                      const Text('Loading...',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary)),
                      const SizedBox(height: 8),
                      const Text(
                          'Please wait while we connect',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary)),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: () => ref.refresh(postsProvider),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (posts) {
              if (posts.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.photo_library_outlined,
                            color: AppColors.textHint, size: 56),
                        const SizedBox(height: 16),
                        const Text('No posts yet',
                            style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        const Text(
                          'Admin will post college updates here',
                          style: TextStyle(
                              color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _PostCard(
                    post: posts[i],
                    currentUser: user,
                  ),
                  childCount: posts.length,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STORIES ROW — all users see stories, only admin can add
// ─────────────────────────────────────────────────────────────────────────────
class _StoriesRow extends ConsumerWidget {
  final List<StoryModel> stories;
  final UserModel? currentUser;
  final bool isAdmin;

  const _StoriesRow({
    required this.stories,
    this.currentUser,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Show row only if there are stories OR if admin (to show Add button)
    if (stories.isEmpty && !isAdmin) return const SizedBox.shrink();

    return SizedBox(
      height: 108,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        children: [
          // Add story button — admin only
          if (isAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AddStoryScreen(author: currentUser!),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: AppColors.border, width: 1.5),
                        color: AppColors.surface,
                      ),
                      child: const Icon(Icons.add,
                          color: AppColors.primary, size: 28),
                    ),
                    const SizedBox(height: 5),
                    const Text('Add Story',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),

          // Story bubbles — visible to ALL
          ...stories.map((story) {
            final viewed =
                story.isViewedBy(currentUser?.uid ?? '');
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () {
                  if (currentUser != null && !viewed) {
                    _storyService.markViewed(
                        story.id, currentUser!.uid);
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StoryViewScreen(
                        story: story,
                        currentUser: currentUser,
                        isAdmin: isAdmin,
                      ),
                    ),
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Black ring = unviewed, grey border = viewed
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: viewed
                            ? null
                            : const LinearGradient(
                                colors: [
                                  Colors.black,
                                  Color(0xFF333333),
                                ],
                              ),
                        border: viewed
                            ? Border.all(
                                color: AppColors.border, width: 2)
                            : null,
                      ),
                      padding: const EdgeInsets.all(2.5),
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: CircleAvatar(
                          radius: 26,
                          backgroundImage:
                              NetworkImage(story.imageUrl),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      width: 66,
                      child: Text(
                        story.authorName.split(' ').first,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: viewed
                              ? AppColors.textHint
                              : AppColors.textPrimary,
                          fontWeight: viewed
                              ? FontWeight.normal
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// POST CARD — same for all users, admin/owner sees delete
// ─────────────────────────────────────────────────────────────────────────────
class _PostCard extends StatelessWidget {
  final PostModel post;
  final UserModel? currentUser;
  const _PostCard({required this.post, this.currentUser});

  bool get _canDelete =>
      currentUser?.isAdmin == true ||
      currentUser?.uid == post.authorUid;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
            child: Row(
              children: [
                _StoryRingAvatar(
                  photoUrl: post.authorPhoto,
                  name: post.authorName,
                  isAdmin: post.authorIsAdmin,
                  isAlumni: post.authorIsAlumni,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(post.authorName,
                              style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5)),
                          const SizedBox(width: 6),
                          if (post.authorIsAdmin)
                            _RoleBadge(
                                label: '⚙️ Admin',
                                color: const Color(0xFFEF4444)),
                          if (!post.authorIsAdmin &&
                              post.authorIsAlumni)
                            _RoleBadge(
                                label: '🎓 Alumni',
                                color: const Color(0xFFF59E0B)),
                        ],
                      ),
                      if (post.authorRole.isNotEmpty)
                        Text(post.authorRole,
                            style: const TextStyle(
                                color: AppColors.textHint,
                                fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (_canDelete)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert,
                        color: AppColors.textHint, size: 20),
                    color: Colors.white,
                    onSelected: (v) {
                      if (v == 'delete') _confirmDelete(context);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline,
                                color: AppColors.error, size: 18),
                            SizedBox(width: 8),
                            Text('Delete',
                                style: TextStyle(
                                    color: AppColors.error)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Image
          if (post.imageUrls.isNotEmpty)
            Image.network(
              post.imageUrls.first,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Container(
                  height: 300,
                  color: AppColors.surface,
                  child: Center(
                    child: CircularProgressIndicator(
                      value: progress.expectedTotalBytes != null
                          ? progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!
                          : null,
                      color: AppColors.primary,
                      strokeWidth: 2,
                    ),
                  ),
                );
              },
              errorBuilder: (_, __, ___) => Container(
                height: 200,
                color: AppColors.surface,
                child: const Center(
                  child: Icon(Icons.broken_image_outlined,
                      color: AppColors.textHint, size: 48),
                ),
              ),
            ),

          // Caption
          if (post.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${post.authorName}  ',
                      style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5),
                    ),
                    TextSpan(
                      text: post.content,
                      style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 13.5,
                          height: 1.4),
                    ),
                  ],
                ),
              ),
            ),

          // Timestamp
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
            child: Text(
              timeago.format(post.createdAt),
              style: const TextStyle(
                  color: AppColors.textHint, fontSize: 11),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Post'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _postService.deletePost(post);
            },
            child: const Text('Delete',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STORY VIEW SCREEN
// ─────────────────────────────────────────────────────────────────────────────
class StoryViewScreen extends StatefulWidget {
  final StoryModel story;
  final UserModel? currentUser;
  final bool isAdmin;

  const StoryViewScreen({
    super.key,
    required this.story,
    this.currentUser,
    required this.isAdmin,
  });

  @override
  State<StoryViewScreen> createState() => _StoryViewScreenState();
}

class _StoryViewScreenState extends State<StoryViewScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressCtrl;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..forward().whenComplete(() {
        if (mounted) Navigator.pop(context);
      });
  }

  @override
  void dispose() {
    _progressCtrl.dispose();
    super.dispose();
  }

  String _timeLeft() {
    final diff = widget.story.expiresAt.difference(DateTime.now());
    if (diff.inHours > 0) return '${diff.inHours}h left';
    return '${diff.inMinutes}m left';
  }

  void _showViewers(BuildContext context) {
    _progressCtrl.stop();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1C),
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.remove_red_eye_outlined,
                    color: Colors.white70, size: 18),
                const SizedBox(width: 8),
                Text(
                  '${widget.story.viewedBy.length} viewer${widget.story.viewedBy.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15),
                ),
              ],
            ),
          ),
          if (widget.story.viewedBy.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No views yet',
                  style: TextStyle(color: Colors.white38)),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.story.viewedBy.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.white12,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.story.viewedBy[i],
                          style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
        ],
      ),
    ).whenComplete(() {
      if (mounted) _progressCtrl.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              widget.story.imageUrl,
              fit: BoxFit.cover,
            ),
            // Top gradient
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
            // Bottom gradient
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: 200,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.center,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
              ),
            ),
            // Progress bar
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 12,
              right: 12,
              child: AnimatedBuilder(
                animation: _progressCtrl,
                builder: (_, __) => LinearProgressIndicator(
                  value: _progressCtrl.value,
                  backgroundColor: Colors.white30,
                  color: Colors.white,
                  minHeight: 2.5,
                ),
              ),
            ),
            // Author + actions
            Positioned(
              top: MediaQuery.of(context).padding.top + 22,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: widget.story.authorPhoto != null
                        ? NetworkImage(widget.story.authorPhoto!)
                        : null,
                    backgroundColor: Colors.grey[800],
                    child: widget.story.authorPhoto == null
                        ? Text(widget.story.authorName[0],
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700))
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.story.authorName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13)),
                      Text(_timeLeft(),
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11)),
                    ],
                  ),
                  const Spacer(),
                  // Eye / viewers — admin only
                  if (widget.isAdmin)
                    GestureDetector(
                      onTap: () => _showViewers(context),
                      child: Row(
                        children: [
                          const Icon(Icons.remove_red_eye_outlined,
                              color: Colors.white70, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            '${widget.story.viewedBy.length}',
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13),
                          ),
                          const SizedBox(width: 14),
                        ],
                      ),
                    ),
                  // Delete — admin only
                  if (widget.isAdmin)
                    GestureDetector(
                      onTap: () async {
                        await _storyService
                            .deleteStory(widget.story.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Icon(Icons.delete_outline,
                          color: Colors.white70, size: 20),
                    ),
                ],
              ),
            ),
            // Caption
            if (widget.story.caption != null &&
                widget.story.caption!.isNotEmpty)
              Positioned(
                bottom: 40,
                left: 16,
                right: 16,
                child: Text(
                  widget.story.caption!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      shadows: [
                        Shadow(
                            color: Colors.black87, blurRadius: 8)
                      ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ADD STORY SCREEN — admin only
// ─────────────────────────────────────────────────────────────────────────────
class AddStoryScreen extends StatefulWidget {
  final UserModel author;
  const AddStoryScreen({super.key, required this.author});

  @override
  State<AddStoryScreen> createState() => _AddStoryScreenState();
}

class _AddStoryScreenState extends State<AddStoryScreen> {
  final _captionCtrl = TextEditingController();
  final _picker = ImagePicker();
  File? _selectedImage;
  bool _uploading = false;

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
        source: source, imageQuality: 85, maxWidth: 1080);
    if (picked != null) {
      setState(() => _selectedImage = File(picked.path));
    }
  }

  void _showPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined,
                  color: AppColors.primary),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: AppColors.primary),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _post() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an image')),
      );
      return;
    }
    setState(() => _uploading = true);
    try {
      await _storyService.createStory(
        author: widget.author,
        imageFile: _selectedImage!,
        caption: _captionCtrl.text.trim().isNotEmpty
            ? _captionCtrl.text.trim()
            : null,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: TextButton(
          onPressed: _uploading ? null : () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        leadingWidth: 80,
        centerTitle: true,
        title: const Text('Add Story',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _uploading ? null : _post,
              child: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary))
                  : const Text('Post',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_uploading)
            const LinearProgressIndicator(color: AppColors.primary),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const Divider(height: 1),
                  GestureDetector(
                    onTap: _uploading ? null : _showPicker,
                    child: _selectedImage != null
                        ? Stack(
                            children: [
                              Image.file(_selectedImage!,
                                  width: double.infinity,
                                  height: 400,
                                  fit: BoxFit.cover),
                              if (!_uploading)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                        () => _selectedImage = null),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.5),
                                        shape: BoxShape.circle,
                                      ),
                                      padding:
                                          const EdgeInsets.all(6),
                                      child: const Icon(Icons.close,
                                          color: Colors.white,
                                          size: 18),
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : Container(
                            width: double.infinity,
                            height: 280,
                            color: AppColors.surface,
                            child: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius:
                                        BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                      color: AppColors.primary,
                                      size: 32),
                                ),
                                const SizedBox(height: 12),
                                const Text('Tap to add image',
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 15)),
                                const SizedBox(height: 4),
                                const Text(
                                    'Stories disappear after 24 hours',
                                    style: TextStyle(
                                        color: AppColors.textHint,
                                        fontSize: 12)),
                              ],
                            ),
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: TextField(
                      controller: _captionCtrl,
                      maxLines: null,
                      enabled: !_uploading,
                      decoration: const InputDecoration(
                        hintText: 'Add a caption (optional)...',
                        border: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  Divider(
                      color:
                          AppColors.border.withValues(alpha: 0.5)),
                  ListTile(
                    onTap: _uploading ? null : _showPicker,
                    leading: const Icon(Icons.photo_library_outlined,
                        color: AppColors.primary),
                    title: Text(
                      _selectedImage == null
                          ? 'Add photo'
                          : 'Change photo',
                      style: const TextStyle(
                          color: AppColors.textPrimary),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.textHint),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CREATE POST SCREEN — admin only
// ─────────────────────────────────────────────────────────────────────────────
class CreatePostScreen extends StatefulWidget {
  final UserModel author;
  const CreatePostScreen({super.key, required this.author});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _captionCtrl = TextEditingController();
  final _picker = ImagePicker();
  File? _selectedImage;
  bool _posting = false;
  double _uploadProgress = 0;

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
        source: source, imageQuality: 85, maxWidth: 1080);
    if (picked != null) {
      setState(() => _selectedImage = File(picked.path));
    }
  }

  void _showImagePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined,
                  color: AppColors.primary),
              title: const Text('Take photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: AppColors.primary),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share() async {
    final caption = _captionCtrl.text.trim();
    if (caption.isEmpty && _selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Add a photo or caption'),
            backgroundColor: AppColors.error),
      );
      return;
    }
    setState(() {
      _posting = true;
      _uploadProgress = 0;
    });
    try {
      List<String> imageUrls = [];
      if (_selectedImage != null) {
        setState(() => _uploadProgress = 0.2);
        final url = await _postService.uploadImage(_selectedImage!);
        imageUrls = [url];
        setState(() => _uploadProgress = 0.9);
      }
      await _postService.createPost(
        author: widget.author,
        content: caption,
        imageUrls: imageUrls,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: TextButton(
          onPressed: _posting ? null : () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 15)),
        ),
        leadingWidth: 80,
        centerTitle: true,
        title: const Text('New Post',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _posting ? null : _share,
              child: _posting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary))
                  : const Text('Share',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_posting)
            LinearProgressIndicator(
              value: _uploadProgress > 0 ? _uploadProgress : null,
              backgroundColor: AppColors.border,
              color: AppColors.primary,
            ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        _StoryRingAvatar(
                          photoUrl: widget.author.photoUrl,
                          name: widget.author.name,
                          isAdmin: widget.author.isAdmin,
                          isAlumni: widget.author.isAlumni,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(widget.author.name,
                                style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14)),
                            const Text('Posting as Admin',
                                style: TextStyle(
                                    color: AppColors.error,
                                    fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _posting ? null : _showImagePicker,
                    child: _selectedImage != null
                        ? Stack(
                            children: [
                              Image.file(_selectedImage!,
                                  width: double.infinity,
                                  fit: BoxFit.cover),
                              if (!_posting)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                        () => _selectedImage = null),
                                    child: Container(
                                      decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.5),
                                          shape: BoxShape.circle),
                                      padding:
                                          const EdgeInsets.all(6),
                                      child: const Icon(Icons.close,
                                          color: Colors.white,
                                          size: 18),
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : Container(
                            width: double.infinity,
                            height: 260,
                            color: AppColors.surface,
                            child: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius:
                                        BorderRadius.circular(16),
                                  ),
                                  child: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                      color: AppColors.primary,
                                      size: 32),
                                ),
                                const SizedBox(height: 12),
                                const Text('Tap to add photo',
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 15)),
                              ],
                            ),
                          ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: TextField(
                      controller: _captionCtrl,
                      maxLines: null,
                      enabled: !_posting,
                      decoration: const InputDecoration(
                        hintText: 'Write a college update...',
                        border: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  Divider(
                      color: AppColors.border.withValues(alpha: 0.5)),
                  ListTile(
                    onTap: _posting ? null : _showImagePicker,
                    leading: const Icon(Icons.photo_library_outlined,
                        color: AppColors.primary),
                    title: Text(
                      _selectedImage == null
                          ? 'Add photo'
                          : 'Change photo',
                      style: const TextStyle(
                          color: AppColors.textPrimary),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.textHint),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────────────────────────────────────
class _StoryRingAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final bool isAdmin;
  final bool isAlumni;

  const _StoryRingAvatar({
    this.photoUrl,
    required this.name,
    this.isAdmin = false,
    this.isAlumni = false,
  });

  @override
  Widget build(BuildContext context) {
    final ringColors = isAdmin
        ? [const Color(0xFFEF4444), const Color(0xFFDC2626)]
        : isAlumni
            ? [const Color(0xFFF59E0B), const Color(0xFFD97706)]
            : [AppColors.primary, const Color(0xFF6366F1)];

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: ringColors),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Container(
          decoration: const BoxDecoration(
              shape: BoxShape.circle, color: Colors.white),
          padding: const EdgeInsets.all(1.5),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.surface,
            backgroundImage:
                photoUrl != null ? NetworkImage(photoUrl!) : null,
            child: photoUrl == null
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14))
                : null,
          ),
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _RoleBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 9.5,
              color: color,
              fontWeight: FontWeight.w700)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// NOTIFICATIONS SCREEN
// ─────────────────────────────────────────────────────────────────────────────
class AppNotificationsScreen extends ConsumerWidget {
  const AppNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme:
            const IconThemeData(color: AppColors.textPrimary),
        title: const Text('Notifications',
            style: TextStyle(color: AppColors.textPrimary)),
      ),
      body: StreamBuilder<List<notif_model.NotificationModel>>(
        stream: _adminService.notificationsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary));
          }
          final notifs = snapshot.data ?? [];
          if (notifs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_outlined,
                      color: AppColors.textHint, size: 56),
                  SizedBox(height: 14),
                  Text('No notifications',
                      style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  Text('Check back later',
                      style:
                          TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifs.length,
            itemBuilder: (_, i) => _NotifCard(
              notif: notifs[i],
              onDelete: user?.isAdmin == true
                  ? () =>
                      _adminService.deleteNotification(notifs[i].id)
                  : null,
            ),
          );
        },
      ),
      floatingActionButton: user?.isAdmin == true
          ? FloatingActionButton.extended(
              onPressed: () => _showPostNotif(context, user!),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Announce',
                  style: TextStyle(color: Colors.white)),
            )
          : null,
    );
  }

  void _showPostNotif(BuildContext context, UserModel admin) {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String selectedType = 'announcement';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Post Announcement',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: ['announcement', 'event', 'alert']
                    .map((t) => ChoiceChip(
                          label: Text(t),
                          selected: selectedType == t,
                          onSelected: (_) =>
                              setState(() => selectedType = t),
                          selectedColor: AppColors.primaryLight,
                          labelStyle: TextStyle(
                              color: selectedType == t
                                  ? AppColors.primary
                                  : AppColors.textSecondary),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Title',
                      border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                  controller: bodyCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Message',
                      border: OutlineInputBorder())),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty ||
                        bodyCtrl.text.trim().isEmpty) return;
                    await _adminService.postNotification(
                      admin: admin,
                      title: titleCtrl.text.trim(),
                      body: bodyCtrl.text.trim(),
                      type: selectedType,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                      minimumSize:
                          const Size(double.infinity, 48)),
                  child: const Text('Post'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotifCard extends StatelessWidget {
  final notif_model.NotificationModel notif;
  final VoidCallback? onDelete;
  const _NotifCard({required this.notif, this.onDelete});

  Color get _color {
    switch (notif.type) {
      case 'event': return const Color(0xFF06B6D4);
      case 'alert': return AppColors.error;
      default: return AppColors.primary;
    }
  }

  IconData get _icon {
    switch (notif.type) {
      case 'event': return Icons.event_rounded;
      case 'alert': return Icons.warning_rounded;
      default: return Icons.campaign_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: _color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(_icon, color: _color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(notif.title,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary))),
              if (onDelete != null)
                IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.error, size: 18),
                    onPressed: onDelete),
            ],
          ),
          const SizedBox(height: 8),
          Text(notif.body,
              style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.5)),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: _color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(notif.type,
                    style: TextStyle(
                        fontSize: 10,
                        color: _color,
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Text('by ${notif.postedByName}',
                  style: const TextStyle(
                      color: AppColors.textHint, fontSize: 11)),
              const Spacer(),
              Text(timeago.format(notif.createdAt),
                  style: const TextStyle(
                      color: AppColors.textHint, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}