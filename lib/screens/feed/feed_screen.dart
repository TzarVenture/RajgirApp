import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/ui.dart';
import '../chat/person_avatar.dart';

typedef _Json = Map<String, dynamic>;

/// Member feed matching the website `/feed` page.
/// Every signed-in role can read, like, comment, reply, save, share, and report.
/// Influencers can also publish text + up to 4 photos or 1 video link.
class FeedScreen extends StatefulWidget {
  /// Optional filter: null / `'all'` (All posts), `'saved'`, or `'mine'` (influencers).
  final String? initialFilter;

  /// Optional single post to display when opened from a notification link (`/feed/:id`).
  final String? initialPostId;
  const FeedScreen({super.key, this.initialFilter, this.initialPostId});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

/// Loads a single feed post by ID for notification deep links (`/feed/:id`).
class FeedPostLinkScreen extends StatelessWidget {
  final String postId;
  const FeedPostLinkScreen({super.key, required this.postId});

  @override
  Widget build(BuildContext context) => FeedScreen(initialPostId: postId);
}

class _FeedScreenState extends State<FeedScreen> {
  final _api = ApiClient();
  final _scroll = ScrollController();

  late String _filter;
  late bool _viewingSinglePost;
  List<_Json> _posts = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  ApiUser? get _user => AuthProvider().currentUser;
  bool get _isInfluencer => _user?.role == ApiRole.INFLUENCER;

  @override
  void initState() {
    super.initState();
    _filter = switch (widget.initialFilter) {
      'saved' => 'saved',
      'mine' => 'mine',
      _ => 'all',
    };
    _viewingSinglePost =
        widget.initialPostId != null && widget.initialPostId!.isNotEmpty;
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingMore || _nextCursor == null || !_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 320) {
      _load(reset: false);
    }
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || _nextCursor == null) return;
      setState(() => _loadingMore = true);
    }
    try {
      if (reset && _viewingSinglePost) {
        final single = await _api.getFeedPost(widget.initialPostId!);
        if (!mounted) return;
        setState(() {
          _posts = [single];
          _nextCursor = null;
          _error = null;
        });
        return;
      }
      final res = await _api.getFeed(
        filter: _filter == 'all' ? null : _filter,
        cursor: reset ? null : _nextCursor,
      );
      final incoming = (res['posts'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      if (!mounted) return;
      setState(() {
        _posts = reset ? incoming : [..._posts, ...incoming];
        _nextCursor = res['nextCursor'] as String?;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (reset) {
        setState(() => _error = errorText(e, 'Could not load the feed.'));
      } else {
        showSnack(
          context,
          errorText(e, 'Could not load more posts.'),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _setFilter(String next) {
    if (!_viewingSinglePost && _filter == next) return;
    setState(() {
      _viewingSinglePost = false;
      _filter = next;
      _posts = [];
      _nextCursor = null;
    });
    _load(reset: true);
  }

  void _replacePost(_Json updated) {
    final id = '${updated['id'] ?? ''}';
    final i = _posts.indexWhere((p) => '${p['id']}' == id);
    if (i < 0) return;
    setState(() {
      _posts = [..._posts.take(i), updated, ..._posts.skip(i + 1)];
    });
  }

  void _patchPost(String id, _Json Function(_Json current) update) {
    final i = _posts.indexWhere((p) => '${p['id']}' == id);
    if (i < 0) return;
    final next = update(_posts[i]);
    setState(() {
      _posts = [..._posts.take(i), next, ..._posts.skip(i + 1)];
    });
  }

  Future<void> _toggleLike(_Json post) async {
    final id = '${post['id']}';
    final wasLiked = post['liked'] == true;
    final count = (post['likeCount'] as num?)?.toInt() ?? 0;
    _patchPost(
      id,
      (cur) => {
        ...cur,
        'liked': !wasLiked,
        'likeCount': (count + (wasLiked ? -1 : 1)).clamp(0, 1 << 30),
      },
    );
    try {
      final res = await _api.setFeedLike(id, !wasLiked);
      if (!mounted) return;
      if (res['likeCount'] != null || res['liked'] != null) {
        _patchPost(
          id,
          (cur) => {
            ...cur,
            'liked': res['liked'] ?? !wasLiked,
            'likeCount': res['likeCount'] ?? (count + (wasLiked ? -1 : 1)),
          },
        );
      }
    } catch (e) {
      if (!mounted) return;
      _patchPost(id, (cur) => {...cur, 'liked': wasLiked, 'likeCount': count});
      showSnack(context, errorText(e, 'Could not update like.'), error: true);
    }
  }

  Future<void> _toggleSave(_Json post) async {
    final id = '${post['id']}';
    final wasSaved = post['saved'] == true;
    _patchPost(id, (cur) => {...cur, 'saved': !wasSaved});
    try {
      final res = await _api.setFeedSave(id, !wasSaved);
      if (!mounted) return;
      final saved = res['saved'] as bool? ?? !wasSaved;
      if (_filter == 'saved' && !saved) {
        setState(
          () => _posts = _posts.where((p) => '${p['id']}' != id).toList(),
        );
      } else {
        _patchPost(id, (cur) => {...cur, 'saved': saved});
      }
      showSnack(
        context,
        saved ? 'Saved to your posts.' : 'Removed from saved.',
      );
    } catch (e) {
      if (!mounted) return;
      _patchPost(id, (cur) => {...cur, 'saved': wasSaved});
      showSnack(context, errorText(e, 'Could not update save.'), error: true);
    }
  }

  Future<void> _share(_Json post) async {
    final id = '${post['id']}';
    final author = (post['author'] as Map?)?['name'] ?? 'Rajgir Marathon';
    final body = '${post['body'] ?? ''}'.trim();
    final url = 'https://rajgirmarathon.com/feed/$id';
    final text = body.isEmpty
        ? '$author on Rajgir Marathon: $url'
        : '$author: $body\n\n$url';
    try {
      final result = await SharePlus.instance.share(ShareParams(text: text));
      if (result.status == ShareResultStatus.dismissed) return;
      final res = await _api.shareFeedPost(id);
      if (mounted && res['shareCount'] != null) {
        _patchPost(id, (cur) => {...cur, 'shareCount': res['shareCount']});
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not share this post.'),
          error: true,
        );
      }
    }
  }

  Future<void> _openComments(_Json post) async {
    final id = '${post['id']}';
    final updatedCount = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CommentsSheet(post: post),
    );
    if (updatedCount != null && mounted) {
      _patchPost(id, (cur) => {...cur, 'commentCount': updatedCount});
    }
  }

  Future<void> _editPost(_Json post) async {
    final media = post['media'] as List? ?? const [];
    final hasAttachment = media.isNotEmpty || post['video'] != null;
    final nextBody = await askText(
      context,
      title: 'Edit post',
      label: 'Post text',
      initial: '${post['body'] ?? ''}',
      submit: 'Save',
      min: hasAttachment ? 0 : 1,
      max: 3000,
    );
    if (nextBody == null || !mounted) return;
    try {
      final updated = await _api.updateFeedPost('${post['id']}', nextBody);
      if (mounted) {
        _replacePost(updated);
        showSnack(context, 'Post updated.');
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e, 'Could not update post.'), error: true);
      }
    }
  }

  Future<void> _deletePost(_Json post) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this post?',
      message: 'This post and its comments will be removed permanently.',
      confirm: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _api.deleteFeedPost('${post['id']}');
      if (mounted) {
        setState(
          () => _posts = _posts
              .where((p) => '${p['id']}' != '${post['id']}')
              .toList(),
        );
        showSnack(context, 'Post deleted.');
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e, 'Could not delete post.'), error: true);
      }
    }
  }

  Future<void> _reportPost(_Json post) async {
    final reported = await showDialog<bool>(
      context: context,
      builder: (_) => _ReportPostDialog(postId: '${post['id']}'),
    );
    if (reported == true && mounted) {
      setState(
        () => _posts = _posts
            .where((p) => '${p['id']}' != '${post['id']}')
            .toList(),
      );
      showSnack(context, 'Post reported. Thanks for letting us know.');
    }
  }

  Future<void> _openComposer() async {
    final created = await showModalBottomSheet<_Json>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _ComposerSheet(),
    );
    if (created != null && mounted) {
      if (_filter == 'all' || _filter == 'mine') {
        setState(() => _posts = [created, ..._posts]);
      } else {
        _setFilter('all');
      }
      showSnack(context, 'Post published.');
    }
  }

  static String _relativeTime(Object? raw) {
    final dt = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 30) return '${diff.inDays}d';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Feed')),
      floatingActionButton: _isInfluencer
          ? FloatingActionButton.extended(
              onPressed: _openComposer,
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('New post'),
            )
          : null,
      body: Column(
        children: [
          // Top profile + All posts / Saved filter bar (matches website left sidebar)
          Container(
            color: AppTheme.surfaceElevated,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                if (user != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        PersonAvatar(
                          name: user.fullName,
                          url: user.avatarUrl,
                          radius: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName.isEmpty
                                    ? user.email
                                    : user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.obsidianHeadings,
                                ),
                              ),
                              Text(
                                user.role == null
                                    ? 'Member'
                                    : RegistrationGuard.roleLabel(user.role!),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.slateMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    _filterChip('all', 'All posts'),
                    const SizedBox(width: 8),
                    _filterChip('saved', 'Saved'),
                    if (_isInfluencer) ...[
                      const SizedBox(width: 8),
                      _filterChip('mine', 'My posts'),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppTheme.borderLight),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: () => _load(reset: true),
              child: _loading
                  ? const SkeletonList(count: 3, height: 220)
                  : _error != null
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      children: [
                        ErrorState(
                          message: _error!,
                          onRetry: () => _load(reset: true),
                        ),
                      ],
                    )
                  : _posts.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          icon: _filter == 'saved'
                              ? Icons.bookmark_border_rounded
                              : Icons.newspaper_outlined,
                          title: _filter == 'saved'
                              ? 'No saved posts'
                              : _filter == 'mine'
                              ? 'No posts yet'
                              : 'Nothing on the feed yet',
                          message: _filter == 'saved'
                              ? 'Tap Save on any post to find it here later.'
                              : _filter == 'mine'
                              ? 'Share a photo, update, or video with the marathon community.'
                              : 'Updates from marathon creators will appear here.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                      itemCount: _posts.length + (_loadingMore ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i >= _posts.length) {
                          return const SkeletonList(
                            count: 1,
                            height: 180,
                            padding: EdgeInsets.symmetric(vertical: 8),
                          );
                        }
                        return _postCard(_posts[i]);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    final active = _filter == key;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _setFilter(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active
                ? AppTheme.crimsonPrimary.withValues(alpha: 0.1)
                : AppTheme.inputFill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? AppTheme.crimsonPrimary : AppTheme.borderLight,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              color: active ? AppTheme.crimsonPrimary : AppTheme.charcoalBody,
            ),
          ),
        ),
      ),
    );
  }

  Widget _postCard(_Json post) {
    final author =
        (post['author'] as Map?)?.cast<String, dynamic>() ?? const {};
    final authorName = '${author['name'] ?? 'Member'}';
    final stageName = '${author['stageName'] ?? ''}'.trim();
    final roleRaw = '${author['role'] ?? ''}';
    final roleLabel = stageName.isNotEmpty
        ? stageName
        : roleRaw.isEmpty
        ? ''
        : roleRaw.toLowerCase().replaceAll('_', ' ');
    final body = '${post['body'] ?? ''}'.trim();
    final media = (post['media'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    final video = (post['video'] as Map?)?.cast<String, dynamic>();
    final liked = post['liked'] == true;
    final saved = post['saved'] == true;
    final likes = (post['likeCount'] as num?)?.toInt() ?? 0;
    final comments = (post['commentCount'] as num?)?.toInt() ?? 0;
    final canEdit = post['canEdit'] == true;
    final canDelete = post['canDelete'] == true;
    final timeText = _relativeTime(post['createdAt']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 8),
            child: Row(
              children: [
                PersonAvatar(
                  name: authorName,
                  url: author['avatarUrl'] as String?,
                  radius: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      if (roleLabel.isNotEmpty)
                        Text(
                          roleLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      if (timeText.isNotEmpty)
                        Text(
                          post['editedAt'] != null
                              ? '$timeText · edited'
                              : timeText,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.coolGrey,
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: AppTheme.slateMuted,
                  ),
                  onSelected: (v) {
                    if (v == 'edit') _editPost(post);
                    if (v == 'delete') _deletePost(post);
                    if (v == 'report') _reportPost(post);
                  },
                  itemBuilder: (_) => [
                    if (canEdit)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit post'),
                      ),
                    if (canDelete)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete post'),
                      ),
                    if (!canEdit)
                      const PopupMenuItem(
                        value: 'report',
                        child: Text('Report post'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (body.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(
                body,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ),
          if (media.isNotEmpty) _mediaGallery(media),
          if (video != null) _videoCard(video),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$likes ${likes == 1 ? 'like' : 'likes'}',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
                ),
                Row(
                  children: [
                    InkWell(
                      onTap: () => _openComments(post),
                      child: Text(
                        '$comments ${comments == 1 ? 'comment' : 'comments'}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ),
                    if (((post['shareCount'] as num?)?.toInt() ?? 0) > 0) ...[
                      Text(
                        '  ·  ',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        '${(post['shareCount'] as num).toInt()} ${(post['shareCount'] as num).toInt() == 1 ? 'share' : 'shares'}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppTheme.borderLight),
          Row(
            children: [
              _actionButton(
                icon: liked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                label: 'Like',
                active: liked,
                onTap: () => _toggleLike(post),
              ),
              _actionButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Comment',
                onTap: () => _openComments(post),
              ),
              _actionButton(
                icon: Icons.share_outlined,
                label: 'Share',
                onTap: () => _share(post),
              ),
              _actionButton(
                icon: saved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                label: 'Save',
                active: saved,
                onTap: () => _toggleSave(post),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openVideoUrl(String raw) async {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.hasScheme) {
      if (mounted) showSnack(context, 'Video link is not valid.', error: true);
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        showSnack(context, 'Could not open video.', error: true);
      }
    } catch (_) {
      if (mounted) showSnack(context, 'Could not open video.', error: true);
    }
  }

  Widget _mediaGallery(List<_Json> media) {
    final first = media.first;
    final url = '${first['url'] ?? ''}';
    if (url.isEmpty) return const SizedBox.shrink();
    if (first['kind'] == 'VIDEO') {
      return _videoCard({'embedUrl': url, 'thumbnailUrl': ''});
    }
    if (media.length == 1) {
      return AspectRatio(
        aspectRatio: 16 / 11,
        child: Image.network(
          url,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppTheme.inputFill,
            alignment: Alignment.center,
            child: Icon(Icons.broken_image_outlined, color: AppTheme.coolGrey),
          ),
        ),
      );
    }
    return SizedBox(
      height: 220,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: media.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final item = media[i];
          final u = '${item['url'] ?? ''}';
          if (item['kind'] == 'VIDEO') {
            return SizedBox(
              width: 260,
              height: 220,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _videoCard({'embedUrl': u, 'thumbnailUrl': ''}),
              ),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              u,
              width: 260,
              height: 220,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 260,
                color: AppTheme.inputFill,
                alignment: Alignment.center,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: AppTheme.coolGrey,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _videoCard(_Json video) {
    final thumb = '${video['thumbnailUrl'] ?? ''}';
    final embed = '${video['embedUrl'] ?? ''}';
    return InkWell(
      onTap: embed.isEmpty ? null : () => _openVideoUrl(embed),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: thumb.isNotEmpty
                ? Image.network(
                    thumb,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Container(color: const Color(0xFF111318)),
                  )
                : Container(color: const Color(0xFF111318)),
          ),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? AppTheme.crimsonPrimary
                      : AppTheme.charcoalBody,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// -----------------------------------------------------------------------------
// Comments & Replies Bottom Sheet
// -----------------------------------------------------------------------------

class _CommentsSheet extends StatefulWidget {
  final _Json post;
  const _CommentsSheet({required this.post});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _api = ApiClient();
  final _ctrl = TextEditingController();
  List<_Json> _comments = [];
  String? _nextCursor;
  bool _loadingMore = false;
  final Map<String, List<_Json>> _replies = {};
  final Map<String, String?> _replyCursors = {};
  final Set<String> _loadingReplies = {};
  bool _loading = true;
  bool _sending = false;
  String? _replyToId;
  String? _replyToName;
  late int _count;

  @override
  void initState() {
    super.initState();
    _count = (widget.post['commentCount'] as num?)?.toInt() ?? 0;
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    if (append) {
      if (_loadingMore || _nextCursor == null) return;
      setState(() => _loadingMore = true);
    }
    try {
      final res = await _api.getFeedComments(
        '${widget.post['id']}',
        cursor: append ? _nextCursor : null,
      );
      final rows = (res['comments'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      if (mounted) {
        setState(() {
          _comments = append ? [..._comments, ...rows] : rows;
          _nextCursor = res['nextCursor'] as String?;
        });
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not load comments.'),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final parentId = _replyToId;
      final created = await _api.addFeedComment(
        '${widget.post['id']}',
        text,
        parentId: parentId,
      );
      if (!mounted) return;
      _ctrl.clear();
      setState(() {
        _replyToId = null;
        _replyToName = null;
        _count++;
        if (parentId == null) {
          _comments = [created, ..._comments];
        } else {
          final target = '${created['parentId'] ?? parentId}';
          if (_replies.containsKey(target)) {
            _replies[target] = [..._replies[target]!, created];
          }
        }
      });
      await _load();
      if (parentId != null && _replies.containsKey(parentId)) {
        await _toggleReplies(parentId, forceReload: true);
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not post comment.'),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleReplies(
    String commentId, {
    bool forceReload = false,
    bool append = false,
  }) async {
    if (!forceReload && !append && _replies.containsKey(commentId)) {
      setState(() {
        _replies.remove(commentId);
        _replyCursors.remove(commentId);
      });
      return;
    }
    final cursor = append ? _replyCursors[commentId] : null;
    if (append && cursor == null) return;
    setState(() => _loadingReplies.add(commentId));
    try {
      final res = await _api.getFeedReplies(
        '${widget.post['id']}',
        commentId,
        cursor: cursor,
      );
      final rows = (res['comments'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
      if (mounted) {
        setState(() {
          _replies[commentId] = append
              ? [...(_replies[commentId] ?? const []), ...rows]
              : rows;
          _replyCursors[commentId] = res['nextCursor'] as String?;
        });
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not load replies.'),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _loadingReplies.remove(commentId));
    }
  }

  Future<void> _delete(String commentId, {String? parentId}) async {
    try {
      final res = await _api.deleteFeedComment(commentId);
      if (!mounted) return;
      setState(() {
        if (parentId != null && _replies.containsKey(parentId)) {
          _replies[parentId] = _replies[parentId]!
              .where((r) => '${r['id']}' != commentId)
              .toList();
        } else {
          _comments = _comments
              .where((c) => '${c['id']}' != commentId)
              .toList();
          _replies.remove(commentId);
        }
        _count =
            (res['commentCount'] as num?)?.toInt() ??
            (_count - 1).clamp(0, 1 << 30);
      });
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not delete comment.'),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_count);
      },
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (_, sc) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Comments ($_count)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(_count),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppTheme.borderLight),
              Expanded(
                child: _loading
                    ? const SkeletonList(count: 4, height: 68)
                    : _comments.isEmpty
                    ? const Center(child: Text('Be the first to comment.'))
                    : ListView.builder(
                        controller: sc,
                        padding: const EdgeInsets.all(14),
                        itemCount:
                            _comments.length + (_nextCursor != null ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= _comments.length) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Center(
                                child: TextButton(
                                  onPressed: _loadingMore
                                      ? null
                                      : () => _load(append: true),
                                  child: Text(
                                    _loadingMore
                                        ? 'Loading…'
                                        : 'Load more comments',
                                  ),
                                ),
                              ),
                            );
                          }
                          final c = _comments[i];
                          final a =
                              (c['author'] as Map?)?.cast<String, dynamic>() ??
                              const {};
                          final replies =
                              (c['replyCount'] as num?)?.toInt() ?? 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PersonAvatar(
                                  name: '${a['name'] ?? 'Member'}',
                                  url: a['avatarUrl'] as String?,
                                  radius: 16,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${a['name'] ?? 'Member'}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${c['body'] ?? ''}',
                                        style: const TextStyle(fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          InkWell(
                                            onTap: () => setState(() {
                                              _replyToId = '${c['id']}';
                                              _replyToName =
                                                  '${a['name'] ?? 'Member'}';
                                            }),
                                            child: Text(
                                              'Reply',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.slateMuted,
                                              ),
                                            ),
                                          ),
                                          if (replies > 0) ...[
                                            const SizedBox(width: 14),
                                            InkWell(
                                              onTap: () =>
                                                  _toggleReplies('${c['id']}'),
                                              child: Text(
                                                _loadingReplies.contains(
                                                      '${c['id']}',
                                                    )
                                                    ? 'Loading…'
                                                    : _replies.containsKey(
                                                        '${c['id']}',
                                                      )
                                                    ? 'Hide replies'
                                                    : 'View $replies ${replies == 1 ? 'reply' : 'replies'}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      AppTheme.crimsonPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (c['canDelete'] == true) ...[
                                            const SizedBox(width: 14),
                                            InkWell(
                                              onTap: () =>
                                                  _delete('${c['id']}'),
                                              child: Text(
                                                'Delete',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.errorRed,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (_replies.containsKey('${c['id']}'))
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Column(
                                            children: [
                                              for (final r
                                                  in _replies['${c['id']}']!)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 8,
                                                      ),
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      PersonAvatar(
                                                        name:
                                                            '${(r['author'] as Map?)?['name'] ?? 'Member'}',
                                                        url:
                                                            (r['author']
                                                                    as Map?)?['avatarUrl']
                                                                as String?,
                                                        radius: 12,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              '${(r['author'] as Map?)?['name'] ?? 'Member'}',
                                                              style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize: 12.5,
                                                              ),
                                                            ),
                                                            Text(
                                                              '${r['body'] ?? ''}',
                                                              style:
                                                                  const TextStyle(
                                                                    fontSize:
                                                                        13,
                                                                  ),
                                                            ),
                                                            if (r['canDelete'] ==
                                                                true)
                                                              Padding(
                                                                padding:
                                                                    const EdgeInsets.only(
                                                                      top: 2,
                                                                    ),
                                                                child: InkWell(
                                                                  onTap: () => _delete(
                                                                    '${r['id']}',
                                                                    parentId:
                                                                        '${c['id']}',
                                                                  ),
                                                                  child: Text(
                                                                    'Delete',
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          11.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      color: AppTheme
                                                                          .errorRed,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              if (_replyCursors['${c['id']}'] !=
                                                  null)
                                                Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: TextButton(
                                                    onPressed:
                                                        _loadingReplies
                                                            .contains(
                                                              '${c['id']}',
                                                            )
                                                        ? null
                                                        : () => _toggleReplies(
                                                            '${c['id']}',
                                                            append: true,
                                                          ),
                                                    child: Text(
                                                      _loadingReplies.contains(
                                                            '${c['id']}',
                                                          )
                                                          ? 'Loading…'
                                                          : 'Load more replies',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              if (_replyToName != null)
                Container(
                  color: AppTheme.inputFill,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Replying to $_replyToName',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() {
                          _replyToId = null;
                          _replyToName = null;
                        }),
                        child: const Icon(Icons.close_rounded, size: 16),
                      ),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          maxLength: 1250,
                          decoration: const InputDecoration(
                            hintText: 'Write a comment…',
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Report Dialog
// -----------------------------------------------------------------------------

class _ReportPostDialog extends StatefulWidget {
  final String postId;
  const _ReportPostDialog({required this.postId});

  @override
  State<_ReportPostDialog> createState() => _ReportPostDialogState();
}

class _ReportPostDialogState extends State<_ReportPostDialog> {
  static const _reasons = [
    ('spam', 'Spam or promotion'),
    ('harassment', 'Harassment or abuse'),
    ('misleading', 'Misleading information'),
    ('inappropriate', 'Inappropriate content'),
    ('other', 'Other'),
  ];
  String _reason = 'spam';
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    try {
      await ApiClient().reportFeedPost(
        widget.postId,
        reason: _reason,
        details: _details.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(
          context,
          errorText(e, 'Could not submit report.'),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report post'),
      content: SingleChildScrollView(
        child: RadioGroup<String>(
          groupValue: _reason,
          onChanged: (v) {
            if (v != null) setState(() => _reason = v);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (value, label) in _reasons)
                RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: value,
                  title: Text(label),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _details,
                maxLines: 2,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: Text(_sending ? 'Sending…' : 'Report'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Influencer Post Composer
// -----------------------------------------------------------------------------

class _ComposerSheet extends StatefulWidget {
  const _ComposerSheet();

  @override
  State<_ComposerSheet> createState() => _ComposerSheetState();
}

class _ComposerSheetState extends State<_ComposerSheet> {
  final _api = ApiClient();
  final _body = TextEditingController();
  final _video = TextEditingController();
  final List<_Json> _uploaded = [];
  bool _busy = false;

  @override
  void dispose() {
    _body.dispose();
    _video.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_uploaded.length >= 4 || _busy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      final res = await _api.uploadFeedMedia(bytes, picked.name);
      if (mounted) {
        setState(() {
          _uploaded.add(res);
          _video.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not upload photo.'),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removePhoto(_Json item) async {
    final id = '${item['id'] ?? ''}';
    setState(() => _uploaded.removeWhere((e) => '${e['id']}' == id));
    if (id.isNotEmpty) {
      try {
        await _api.discardFeedMedia(id);
      } catch (_) {}
    }
  }

  Future<void> _publish() async {
    if (_busy) return;
    final body = _body.text.trim();
    final videoUrl = _video.text.trim();
    if (body.isEmpty && _uploaded.isEmpty && videoUrl.isEmpty) {
      showSnack(
        context,
        'Write something or add a photo or video link.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await _api.createFeedPost(
        body: body,
        mediaIds: _uploaded.map((e) => '${e['id']}').toList(),
        videoUrl: _uploaded.isEmpty ? videoUrl : null,
      );
      if (mounted) Navigator.of(context).pop(created);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(
          context,
          errorText(e, 'Could not publish post.'),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'New post',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              maxLines: 4,
              maxLength: 3000,
              decoration: const InputDecoration(
                hintText: 'Share a training update, race tip, or story…',
              ),
            ),
            if (_uploaded.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in _uploaded)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            '${item['url'] ?? ''}',
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: InkWell(
                            onTap: () => _removePhoto(item),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            if (_uploaded.isEmpty)
              TextField(
                controller: _video,
                decoration: const InputDecoration(
                  labelText: 'YouTube / Vimeo video link (optional)',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _busy || _uploaded.length >= 4 ? null : _addPhoto,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text('Photo (${_uploaded.length}/4)'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _busy ? null : _publish,
                  child: Text(_busy ? 'Publishing…' : 'Publish'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
