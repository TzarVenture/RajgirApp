import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../models/race_entry_rules.dart' show istDay;
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'photo_viewer.dart';

typedef _Json = Map<String, dynamic>;

String _text(Object? v) => '${v ?? ''}'.trim();

Future<void> _open(BuildContext context, Object? url) async {
  final uri = Uri.tryParse(_text(url));
  var ok = false;
  try {
    ok =
        uri != null &&
        uri.hasScheme &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    showSnack(context, 'Could not open this link.', error: true);
  }
}

/// Public photos, videos, community posts, press releases and press kit (backend /content/*), the
/// same as the website's media page. With [raceDay] it shows the race-day photos (with the search
/// by bib) and race videos of the website's results pages.
class MediaScreen extends StatelessWidget {
  final bool raceDay;
  final int initialTab;

  /// Searches the race-day photos for this bib straight away.
  final String? bib;
  const MediaScreen({
    super.key,
    this.raceDay = false,
    this.initialTab = 0,
    this.bib,
  });

  @override
  Widget build(BuildContext context) {
    final section = raceDay ? 'RACE_DAY' : 'EVENT';
    final tabs = <(String, Widget)>[
      (raceDay ? 'Photos' : 'Albums', _AlbumsTab(section: section, bib: bib)),
      ('Videos', _VideosTab(section: section)),
      if (!raceDay) ...[
        ('Community', const _CommunityTab()),
        ('Press', const _PressTab()),
        ('Press kit', const _PressKitTab()),
      ],
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(
          title: Text(raceDay ? 'Race photos and videos' : 'Media'),
          bottom: TabBar(
            isScrollable: !raceDay,
            tabAlignment: raceDay ? null : TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
        ),
        body: TabBarView(children: [for (final t in tabs) t.$2]),
      ),
    );
  }
}

/// Loads a list page by page, with the same loading, error and empty states everywhere.
class _PagedList extends StatefulWidget {
  final Future<_Json> Function(int page) load;

  /// Where the rows are in the answer.
  final String field;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;

  /// Shown above the rows once loaded, also when there are none.
  final Widget Function(_Json first)? header;
  final Widget Function(BuildContext, List<_Json>) sliver;
  const _PagedList({
    required this.load,
    this.field = 'items',
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    this.header,
    required this.sliver,
  });

  @override
  State<_PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<_PagedList>
    with AutomaticKeepAliveClientMixin {
  _Json? _first;
  List<_Json> _items = const [];
  int _page = 0;
  int _total = 0;
  Object? _error;
  bool _loadingMore = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final data = await widget.load(1);
      if (!mounted) return;
      setState(() {
        _error = null;
        _first = data;
        _items = _rows(data);
        _page = 1;
        _total = (data['total'] as num?)?.toInt() ?? _items.length;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<_Json> _rows(_Json data) => [
    for (final e in (data[widget.field] as List?) ?? const [])
      (e as Map).cast<String, dynamic>(),
  ];

  Future<void> _more() async {
    setState(() => _loadingMore = true);
    await runWithSnack(context, () async {
      final rows = _rows(await widget.load(_page + 1));
      _page++;
      _items = [..._items, ...rows];
      // Nothing came back: there is no more, whatever the total says.
      if (rows.isEmpty) _total = _items.length;
    });
    if (mounted) setState(() => _loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final first = _first;
    if (first == null) {
      return ListView(
        padding: EdgeInsets.all(_error == null ? 0 : 16),
        children: [
          if (_error == null)
            const SkeletonList(count: 4, height: 140)
          else
            ErrorState(
              message: errorText(_error!, 'Please try again in a moment.'),
              onRetry: () {
                setState(() => _error = null);
                _refresh();
              },
            ),
        ],
      );
    }
    return RefreshIndicator(
      color: AppTheme.crimsonPrimary,
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.header != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(child: widget.header!(first)),
            ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: _items.isEmpty
                ? SliverToBoxAdapter(
                    child: EmptyState(
                      icon: widget.emptyIcon,
                      title: widget.emptyTitle,
                      message: widget.emptyMessage,
                    ),
                  )
                : widget.sliver(context, _items),
          ),
          if (_items.isNotEmpty && _items.length < _total)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverToBoxAdapter(
                child: CustomButton(
                  text: 'Show more (${_items.length} of $_total)',
                  variant: ButtonVariant.outline,
                  width: double.infinity,
                  isLoading: _loadingMore,
                  onPressed: _more,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final _titleStyle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w600,
  color: AppTheme.obsidianHeadings,
);
final _smallStyle = TextStyle(
  fontSize: 12,
  color: AppTheme.slateMuted,
  height: 1.4,
);

// ------------------------------------------------------------------ Albums

class _AlbumsTab extends StatelessWidget {
  final String section;
  final String? bib;
  const _AlbumsTab({required this.section, this.bib});

  @override
  Widget build(BuildContext context) {
    final raceDay = section == 'RACE_DAY';
    return _PagedList(
      load: (page) => ApiClient().getMediaAlbums(section: section, page: page),
      header: raceDay ? (_) => _BibPhotos(initialBib: bib) : null,
      emptyIcon: Icons.photo_library_outlined,
      emptyTitle: 'No albums yet',
      emptyMessage: raceDay
          ? 'Race-day photos will appear here after the race.'
          : 'Photo albums will appear here soon.',
      sliver: (context, albums) => SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 260,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 146 + MediaQuery.textScalerOf(context).scale(60),
        ),
        itemCount: albums.length,
        itemBuilder: (context, i) {
          final a = albums[i];
          final day = istDay(_text(a['eventDate'] ?? a['publishedAt']));
          return StatusCard(
            padding: EdgeInsets.zero,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _AlbumScreen(
                  slug: _text(a['slug']),
                  title: _text(a['title']),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: MediaThumb(a['coverUrl'] as String?)),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _text(a['title']),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _titleStyle.copyWith(fontSize: 13),
                      ),
                      Text(
                        [
                          '${a['photoCount'] ?? 0} photos',
                          if (day != null) day,
                        ].join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _smallStyle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Finds the race-day photos tagged with a bib number.
class _BibPhotos extends StatefulWidget {
  final String? initialBib;
  const _BibPhotos({this.initialBib});

  @override
  State<_BibPhotos> createState() => _BibPhotosState();
}

class _BibPhotosState extends State<_BibPhotos> {
  late final _ctrl = TextEditingController(text: widget.initialBib ?? '');
  String _bib = '';
  List<_Json>? _photos;
  Object? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (_ctrl.text.trim().isNotEmpty) _search();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final bib = _ctrl.text.trim();
    if (bib.isEmpty || _loading) return;
    setState(() {
      _bib = bib;
      _loading = true;
      _error = null;
      _photos = null;
    });
    try {
      _photos = await ApiClient().getPhotosByBib(bib);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              maxLength: 12,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                hintText: 'Your bib number',
                counterText: '',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: _loading ? null : _search,
            child: const Text('Find photos'),
          ),
        ],
      ),
      if (_loading) ...[
        const SizedBox(height: 12),
        const SkeletonList(count: 1, height: 110),
      ] else if (_error != null)
        ErrorState(
          message: errorText(_error!, 'Please try again in a moment.'),
          onRetry: _search,
        )
      else if (_photos != null) ...[
        const SizedBox(height: 16),
        SectionHeader(title: 'Photos for bib $_bib'),
        if (_photos!.isEmpty)
          Text(
            'No photos are tagged with this bib yet. Photos are tagged over the days after the race; you can also browse the albums below.',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.charcoalBody,
              height: 1.45,
            ),
          )
        else
          PhotoGrid(photos: _photos!),
      ],
      const SizedBox(height: 16),
      const SectionHeader(title: 'Race-day albums'),
    ],
  );
}

class _AlbumScreen extends StatelessWidget {
  final String slug;
  final String title;
  const _AlbumScreen({required this.slug, required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(title: Text(title.isEmpty ? 'Album' : title)),
    body: _PagedList(
      load: (_) => ApiClient().getMediaAlbum(slug),
      header: (album) {
        final day = istDay(_text(album['eventDate'] ?? album['publishedAt']));
        final about = _text(album['description']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (day != null) Text(day, style: _smallStyle),
            if (about.isNotEmpty)
              Text(
                about,
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.charcoalBody,
                  height: 1.45,
                ),
              ),
          ],
        );
      },
      emptyIcon: Icons.photo_library_outlined,
      emptyTitle: 'No photos yet',
      emptyMessage: 'Photos will appear in this album soon.',
      sliver: (context, items) {
        final photos = items.where((e) => e['kind'] == 'IMAGE').toList();
        return SliverGrid.builder(
          gridDelegate: PhotoGrid.delegate,
          itemCount: photos.length,
          itemBuilder: (_, i) => PhotoTile(photos: photos, index: i),
        );
      },
    ),
  );
}

// ------------------------------------------------------------------ Videos and community

/// A picture (with a play button for videos), its words and what a tap does.
class _MediaCard extends StatelessWidget {
  final _Json item;
  final String? creator;
  final bool isPhoto;
  final String? action;
  final VoidCallback onTap;
  const _MediaCard({
    required this.item,
    this.creator,
    this.isPhoto = false,
    this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = _text(item['title']);
    final caption = _text(item['caption']);
    return StatusCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MediaThumb(
                  (isPhoto ? item['url'] : item['thumbnailUrl']) as String?,
                  fallback: isPhoto
                      ? Icons.image_outlined
                      : Icons.videocam_outlined,
                ),
                if (!isPhoto)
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
                if ((creator ?? '').isNotEmpty)
                  Text(
                    creator!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                Text(
                  title.isEmpty ? (isPhoto ? 'Photo' : 'Video') : title,
                  style: _titleStyle,
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(caption, style: _smallStyle.copyWith(fontSize: 13)),
                ],
                if (action != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    action!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.charcoalBody,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideosTab extends StatelessWidget {
  final String section;
  const _VideosTab({required this.section});

  @override
  Widget build(BuildContext context) => _PagedList(
    load: (page) => ApiClient().getMediaVideos(section: section, page: page),
    emptyIcon: Icons.videocam_outlined,
    emptyTitle: 'No videos yet',
    emptyMessage: section == 'RACE_DAY'
        ? 'Finish-line and highlight videos will appear here soon.'
        : 'Videos will appear here soon.',
    sliver: (context, videos) => SliverList.separated(
      itemCount: videos.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _MediaCard(
        item: videos[i],
        onTap: () => _open(context, videos[i]['url'] ?? videos[i]['embedUrl']),
      ),
    ),
  );
}

class _CommunityTab extends StatelessWidget {
  const _CommunityTab();

  @override
  Widget build(BuildContext context) => _PagedList(
    load: (_) => ApiClient().getMediaHighlights(),
    field: 'community',
    emptyIcon: Icons.groups_outlined,
    emptyTitle: 'No community posts yet',
    emptyMessage:
        'Creator reels, videos and runner photos will appear here soon.',
    sliver: (context, items) => SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final item = items[i];
        final uploaded = item['source'] == 'UPLOAD';
        final isPhoto =
            item['kind'] == 'IMAGE' && (uploaded || item['source'] == 'LINK');
        return _MediaCard(
          item: item,
          creator: _text(item['creatorHandle']),
          isPhoto: isPhoto,
          action: uploaded ? null : 'Open original post',
          onTap: () => isPhoto && uploaded
              ? openPhotos(context, [item], 0)
              : _open(context, item['url']),
        );
      },
    ),
  );
}

// ------------------------------------------------------------------ Press

class _PressTab extends StatelessWidget {
  const _PressTab();

  @override
  Widget build(BuildContext context) => _PagedList(
    load: (page) => ApiClient().getPressReleases(page: page),
    emptyIcon: Icons.article_outlined,
    emptyTitle: 'No press releases yet',
    emptyMessage: 'Official announcements will appear here soon.',
    sliver: (context, items) => SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final p = items[i];
        final summary = _text(p['summary']);
        return StatusCard(
          padding: const EdgeInsets.all(12),
          onTap: () => _openPress(context, p),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: MediaThumb(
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
                      istDay(_text(p['publishedAt'])) ?? '',
                      style: _smallStyle,
                    ),
                    Text(_text(p['title']), style: _titleStyle),
                    if (summary.isNotEmpty)
                      Text(
                        summary,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: _smallStyle.copyWith(
                          color: AppTheme.charcoalBody,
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
  );
}

void _openPress(BuildContext context, _Json p) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => _PressScreen(slug: _text(p['slug']))));

class _PressScreen extends StatefulWidget {
  final String slug;
  const _PressScreen({required this.slug});

  @override
  State<_PressScreen> createState() => _PressScreenState();
}

class _PressScreenState extends State<_PressScreen> {
  late Future<_Json> _future = ApiClient().getPressRelease(widget.slug);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(title: const Text('Press release')),
    body: FutureBuilder<_Json>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SkeletonList(count: 2, height: 160);
        }
        final p = snap.data;
        if (snap.hasError || p == null || p.isEmpty) {
          return ListView(
            children: [
              ErrorState(
                message: errorText(
                  snap.error ?? '',
                  'This press release is not available.',
                ),
                onRetry: () => setState(() {
                  _future = ApiClient().getPressRelease(widget.slug);
                }),
              ),
            ],
          );
        }
        final summary = _text(p['summary']);
        final more = [
          for (final m in (p['more'] as List?) ?? const [])
            (m as Map).cast<String, dynamic>(),
        ];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_text(p['coverUrl']).isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: MediaThumb(p['coverUrl'] as String?),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Text(istDay(_text(p['publishedAt'])) ?? '', style: _smallStyle),
            const SizedBox(height: 4),
            Text(_text(p['title']), style: _titleStyle.copyWith(fontSize: 20)),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(summary, style: _titleStyle.copyWith(height: 1.4)),
            ],
            const SizedBox(height: 12),
            SelectableText(
              _text(p['body']),
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppTheme.charcoalBody,
              ),
            ),
            if (_text(p['attachmentUrl']).isNotEmpty) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _open(context, p['attachmentUrl']),
                icon: const Icon(Icons.download_rounded),
                label: Text('Download ${p['attachmentName'] ?? 'attachment'}'),
              ),
            ],
            if (more.isNotEmpty) ...[
              const SizedBox(height: 28),
              const SectionHeader(title: 'More press releases'),
              for (final m in more)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StatusCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => _openPress(context, m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          istDay(_text(m['publishedAt'])) ?? '',
                          style: _smallStyle,
                        ),
                        Text(_text(m['title']), style: _titleStyle),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}

class _PressKitTab extends StatelessWidget {
  const _PressKitTab();

  static String _size(Object? bytes) {
    final n = bytes is num ? bytes.toDouble() : 0.0;
    if (n <= 0) return '';
    return n < 1024 * 1024
        ? '${(n / 1024).ceil()} KB'
        : '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) => _PagedList(
    load: (_) => ApiClient().getPressKit(),
    header: (_) => Text(
      'Official logos, fact sheets and photos for editorial use.',
      style: TextStyle(fontSize: 14, color: AppTheme.charcoalBody),
    ),
    emptyIcon: Icons.folder_open_outlined,
    emptyTitle: 'No files yet',
    emptyMessage: 'The press kit will be available here soon.',
    sliver: (context, items) => SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final f = items[i];
        final title = _text(f['title']);
        final name = _text(f['fileName']);
        final about = [
          if (title.isNotEmpty) name,
          _size(f['bytes']),
          _text(f['caption']),
        ].where((s) => s.isNotEmpty).join(', ');
        return StatusCard(
          padding: const EdgeInsets.all(12),
          onTap: () => _open(context, f['url']),
          child: Row(
            children: [
              Icon(
                f['kind'] == 'IMAGE'
                    ? Icons.image_outlined
                    : Icons.description_outlined,
                color: AppTheme.crimsonPrimary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isNotEmpty
                          ? title
                          : name.isEmpty
                          ? 'File'
                          : name,
                      style: _titleStyle,
                    ),
                    if (about.isNotEmpty) Text(about, style: _smallStyle),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.download_rounded,
                size: 20,
                color: AppTheme.slateMuted,
              ),
            ],
          ),
        );
      },
    ),
  );
}
