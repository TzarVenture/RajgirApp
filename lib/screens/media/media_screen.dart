import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';

typedef _Json = Map<String, dynamic>;

List<_Json> _items(_Json m) => ((m['items'] as List?) ?? [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList();

String _date(dynamic v) {
  final s = (v ?? '').toString();
  return s.length >= 10 ? s.substring(0, 10) : s;
}

Future<void> _open(BuildContext context, String? url) async {
  final uri = Uri.tryParse(url ?? '');
  if (uri == null ||
      !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }
}

/// Public photos, videos and press releases (backend /content/*), same as the website /media page.
class MediaScreen extends StatelessWidget {
  const MediaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(
          title: const Text('Media'),
          bottom: const TabBar(
            labelColor: AppTheme.crimsonPrimary,
            indicatorColor: AppTheme.crimsonPrimary,
            unselectedLabelColor: AppTheme.slateMuted,
            tabs: [
              Tab(text: 'Albums'),
              Tab(text: 'Videos'),
              Tab(text: 'Press'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_AlbumsTab(), _VideosTab(), _PressTab()],
        ),
      ),
    );
  }
}

/// Loads one page of items and shows loading / error / empty states consistently.
class _Loader extends StatefulWidget {
  final Future<_Json> Function() load;
  final String empty;
  final Widget Function(BuildContext, List<_Json>) builder;
  const _Loader({
    required this.load,
    required this.empty,
    required this.builder,
  });

  @override
  State<_Loader> createState() => _LoaderState();
}

class _LoaderState extends State<_Loader> with AutomaticKeepAliveClientMixin {
  late Future<_Json> _future = widget.load();

  @override
  bool get wantKeepAlive => true;

  Future<void> _refresh() async {
    setState(() => _future = widget.load());
    await _future.catchError((_) => <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<_Json>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
          );
        }
        if (snap.hasError) {
          final msg = snap.error is ApiException
              ? (snap.error as ApiException).message
              : 'Could not load media.';
          return _Message(
            icon: Icons.cloud_off_rounded,
            text: msg,
            action: 'Try again',
            onAction: _refresh,
          );
        }
        final items = _items(snap.data ?? {});
        if (items.isEmpty) {
          return _Message(
            icon: Icons.photo_library_outlined,
            text: widget.empty,
          );
        }
        return RefreshIndicator(
          color: AppTheme.crimsonPrimary,
          onRefresh: _refresh,
          child: widget.builder(context, items),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const _Message({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppTheme.coolGrey),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.slateMuted, fontSize: 14),
            ),
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String? url;
  final IconData fallback;
  const _Thumb(this.url, {this.fallback = Icons.image_outlined});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppTheme.inputFill,
      alignment: Alignment.center,
      child: Icon(fallback, color: AppTheme.coolGrey, size: 32),
    );
    if ((url ?? '').isEmpty) return placeholder;
    return Image.network(
      url!,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

// ------------------------------------------------------------------ Albums

class _AlbumsTab extends StatelessWidget {
  const _AlbumsTab();

  @override
  Widget build(BuildContext context) {
    return _Loader(
      load: () => ApiClient().getMediaAlbums(),
      empty: 'No photo albums published yet.',
      builder: (context, albums) => GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.82,
        ),
        itemCount: albums.length,
        itemBuilder: (context, i) {
          final a = albums[i];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _AlbumScreen(
                  slug: '${a['slug']}',
                  title: '${a['title'] ?? 'Album'}',
                ),
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SizedBox(
                      width: double.infinity,
                      child: _Thumb(a['coverUrl'] as String?),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${a['title'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${a['photoCount'] ?? 0} photos · ${_date(a['eventDate'] ?? a['publishedAt'])}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AlbumScreen extends StatelessWidget {
  final String slug;
  final String title;
  const _AlbumScreen({required this.slug, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: Text(title)),
      body: _Loader(
        load: () => ApiClient().getMediaAlbum(slug),
        empty: 'This album has no photos yet.',
        builder: (context, items) {
          final photos = items.where((e) => e['kind'] == 'IMAGE').toList();
          return GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: photos.length,
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _PhotoViewer(photos: photos, initial: i),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: _Thumb(
                  (photos[i]['thumbnailUrl'] ?? photos[i]['url']) as String?,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  final List<_Json> photos;
  final int initial;
  const _PhotoViewer({required this.photos, required this.initial});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: PageView.builder(
        controller: PageController(initialPage: initial),
        itemCount: photos.length,
        itemBuilder: (context, i) {
          final p = photos[i];
          return Column(
            children: [
              Expanded(
                child: InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      '${p['url']}',
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
              if ((p['caption'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '${p['caption']}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ Videos

class _VideosTab extends StatelessWidget {
  const _VideosTab();

  @override
  Widget build(BuildContext context) {
    return _Loader(
      load: () => ApiClient().getMediaVideos(),
      empty: 'No videos published yet.',
      builder: (context, videos) => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: videos.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final v = videos[i];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _open(context, (v['url'] ?? v['embedUrl']) as String?),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _Thumb(
                          v['thumbnailUrl'] as String?,
                          fallback: Icons.videocam_outlined,
                        ),
                        const Center(
                          child: CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.black54,
                            child: Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 34,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${v['title'] ?? 'Video'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if ((v['caption'] ?? '').toString().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${v['caption']}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ Press

class _PressTab extends StatelessWidget {
  const _PressTab();

  @override
  Widget build(BuildContext context) {
    return _Loader(
      load: () => ApiClient().getPressReleases(),
      empty: 'No press releases yet.',
      builder: (context, items) => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final p = items[i];
          return Material(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _PressScreen(slug: '${p['slug']}'),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 72,
                        height: 72,
                        child: _Thumb(
                          p['coverUrl'] as String?,
                          fallback: Icons.article_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _date(p['publishedAt']),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${p['title'] ?? ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          if ((p['summary'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${p['summary']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.charcoalBody,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PressScreen extends StatefulWidget {
  final String slug;
  const _PressScreen({required this.slug});

  @override
  State<_PressScreen> createState() => _PressScreenState();
}

class _PressScreenState extends State<_PressScreen> {
  late final Future<_Json> _future = ApiClient().getPressRelease(widget.slug);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Press Release')),
      body: FutureBuilder<_Json>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            );
          }
          final p = snap.data;
          if (snap.hasError || p == null || p.isEmpty) {
            return const _Message(
              icon: Icons.article_outlined,
              text: 'This press release is not available.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if ((p['coverUrl'] ?? '').toString().isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _Thumb(p['coverUrl'] as String?),
                  ),
                ),
              const SizedBox(height: 14),
              Text(
                _date(p['publishedAt']),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${p['title'] ?? ''}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              if ((p['summary'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${p['summary']}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SelectableText(
                '${p['body'] ?? ''}',
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: AppTheme.charcoalBody,
                ),
              ),
              if ((p['attachmentUrl'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () =>
                      _open(context, p['attachmentUrl'] as String?),
                  icon: const Icon(Icons.download_rounded),
                  label: Text(
                    'Download ${p['attachmentName'] ?? 'attachment'}',
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
