import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/utils/sheets.dart';
import '../../widgets/ui.dart';
import 'admin_widgets.dart';

const _sections = {'EVENT': 'Event', 'RACE_DAY': 'Race day'};
const _pictures = ['jpg', 'jpeg', 'png', 'webp'];

bool _live(Json r) => r['status'] == 'PUBLISHED';

/// A release with a later date is live only from then on.
bool _scheduled(Json r) =>
    _live(r) &&
    (DateTime.tryParse('${r['publishedAt']}')?.isAfter(DateTime.now()) ??
        false);

String _status(Json r) => _scheduled(r)
    ? 'Scheduled for ${formatInstant(r['publishedAt'])}'
    : switch (r['status']) {
        'PUBLISHED' => 'Live',
        'HIDDEN' => 'Hidden',
        _ => 'Draft',
      };

Color _color(Json r) =>
    adminStatusColor(_scheduled(r) ? 'PENDING' : r['status']);

Object? _orNull(Object? text) => '${text ?? ''}'.isEmpty ? null : text;

/// Photo albums of the event and race day.
class AdminAlbumsTab extends StatefulWidget {
  const AdminAlbumsTab({super.key});

  @override
  State<AdminAlbumsTab> createState() => _AdminAlbumsTabState();
}

class _AdminAlbumsTabState extends AdminState<AdminAlbumsTab> {
  Map<String, String> _races = const {};

  Future<List<Json>> _load() async {
    final (albums, races) = await (
      api.getAdminAlbums(),
      api.getAdminEvents(),
    ).wait;
    _races = {for (final r in races) '${r['id']}': '${r['distance']}'};
    return albums;
  }

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Albums',
        load: _load,
        empty: 'No albums yet',
        searchHint: 'Album title',
        search: (r) => [r['title'], r['description']],
        filters: {
          'All': (_) => true,
          for (final s in _sections.entries)
            s.value: (r) => r['section'] == s.key,
          'Not live': (r) => !_live(r),
        },
        actions: [adminAction('New album', _edit, primary: true)],
        card: _album,
      ),
    ],
  );

  Widget _album(Json r) {
    final id = '${r['id']}';
    return AdminCard(
      title: '${r['title']}',
      status: _status(r),
      statusColor: _color(r),
      image: '${r['coverUrl'] ?? ''}',
      facts: adminFacts([
        _sections[r['section']],
        '${asInt(r['itemCount'])} photos',
        (r['raceCategory'] as Map?)?['distance'],
        formatDay(r['eventDate']),
      ]),
      body: '${r['description'] ?? ''}',
      actions: [
        adminAction(
          'Delete',
          () => confirmRun(
            'Delete "${r['title']}"?',
            'Its ${asInt(r['itemCount'])} photos are deleted too. This cannot be undone.',
            'Delete',
            () => api.deleteAdminAlbum(id),
            'Album deleted.',
          ),
        ),
        adminAction('Edit', () => _edit(r)),
        adminAction(
          _live(r) ? 'Hide' : 'Publish',
          () => run(
            () =>
                api.setAdminAlbumStatus(id, _live(r) ? 'HIDDEN' : 'PUBLISHED'),
            _live(r) ? 'Album hidden.' : 'Album is live.',
          ),
        ),
        adminAction('Open photos', () => _open(r), primary: true),
      ],
    );
  }

  Future<void> _open(Json r) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _AlbumScreen(album: r)),
    );
    await list.currentState?.reload();
  }

  void _edit([Json? r]) => form(
    r == null ? 'New album' : 'Edit album',
    AdminForm(
      submit: r == null ? 'Create album' : 'Save',
      intro: r == null
          ? 'It stays a draft until you publish it, so you can add photos first.'
          : null,
      fields: [
        AdminField('title', 'Title', min: 3, max: 160, initial: r?['title']),
        AdminField.choice(
          'section',
          'Shown under',
          _sections,
          initial: '${r?['section'] ?? 'EVENT'}',
          hint: 'Race day photos can be found by bib number.',
        ),
        AdminField.choice(
          'raceCategoryId',
          'Race',
          {
            '': 'All races',
            ..._races,
            // A race may have been removed since the album was made.
            if (r?['raceCategoryId'] != null &&
                !_races.containsKey(r!['raceCategoryId']))
              '${r['raceCategoryId']}': 'Earlier race',
          },
          initial: '${r?['raceCategoryId'] ?? ''}',
          when: (v) => v['section'] == 'RACE_DAY',
        ),
        AdminField.date(
          'eventDate',
          'Date (optional)',
          initial: _orNull('${r?['eventDate'] ?? ''}'.split('T').first),
          optional: true,
        ),
        AdminField(
          'description',
          'Description (optional)',
          min: 0,
          max: 1000,
          lines: 3,
          initial: r?['description'],
        ),
        if (r != null)
          AdminField(
            'slug',
            'Web address',
            min: 3,
            max: 100,
            initial: r['slug'],
            pattern: r'^[a-z0-9]+(-[a-z0-9]+)*$',
            problem: 'Use small letters, numbers and single dashes',
            hint: 'Links shared earlier stop working when you change it.',
          ),
      ],
      save: (v) {
        final body = {
          ...v,
          'description': _orNull(v['description']),
          'raceCategoryId': _orNull(v['raceCategoryId']),
        };
        if (r == null) return api.createAdminAlbum(body);
        if (v['slug'] == r['slug']) body.remove('slug');
        return api.updateAdminAlbum('${r['id']}', body);
      },
    ),
    'Album saved.',
  );
}

/// The photos of one album.
class _AlbumScreen extends StatefulWidget {
  final Json album;
  const _AlbumScreen({required this.album});

  @override
  State<_AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends AdminState<_AlbumScreen> {
  late final _id = '${widget.album['id']}';
  late final _raceDay = widget.album['section'] == 'RACE_DAY';
  Object? _cover;
  List<Json> _items = const [];

  Future<List<Json>> _load() async {
    final album = await api.getAdminAlbum(_id);
    _cover = album['coverItemId'];
    return _items = [
      for (final i in (album['items'] as List?) ?? const [])
        (i as Map).cast<String, dynamic>(),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.album['title']}')),
    body: AdminSections(
      key: list,
      sections: [
        AdminSection(
          label: 'Photos',
          load: _load,
          empty: 'No photos yet',
          searchHint: _raceDay
              ? 'Bib, caption or file name'
              : 'Caption or file name',
          search: (i) => [
            i['title'],
            i['caption'],
            i['originalName'],
            ...(i['bibNumbers'] as List?) ?? const [],
          ],
          filters: {
            'All': (_) => true,
            if (_raceDay)
              'Without bib': (i) =>
                  ((i['bibNumbers'] as List?) ?? const []).isEmpty,
            'Hidden': (i) => !_live(i),
          },
          actions: [
            adminAction('Add photos', _add, primary: true),
            adminAction('Change order', _order),
            if (_raceDay) adminAction('Upload bib list', _tags),
          ],
          card: _photo,
        ),
      ],
    ),
  );

  Widget _photo(Json i) {
    final id = '${i['id']}';
    final bibs = ((i['bibNumbers'] as List?) ?? const []).join(', ');
    return AdminCard(
      title: '${i['title'] ?? i['originalName'] ?? 'Photo'}',
      status: id == '$_cover'
          ? 'Cover, ${_status(i).toLowerCase()}'
          : _status(i),
      statusColor: _color(i),
      image: '${i['thumbnailUrl'] ?? i['url'] ?? ''}',
      facts: adminFacts([
        if (bibs.isNotEmpty) 'Bibs $bibs',
        if (i['title'] != null) i['originalName'],
      ]),
      body: '${i['caption'] ?? ''}',
      actions: [
        ..._itemActions(this, i, bibs: _raceDay),
        if (id != '$_cover')
          adminAction(
            'Use as cover',
            () => run(
              () => api.updateAdminAlbum(_id, {'coverItemId': id}),
              'Cover changed.',
            ),
          ),
      ],
    );
  }

  Future<void> _add() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: _pictures,
      allowMultiple: true,
    );
    if (picked == null || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UploadDialog(albumId: _id, files: picked.files),
    );
    await list.currentState?.reload();
  }

  Future<void> _order() async {
    if (_items.length < 2) return;
    final ids = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => _OrderScreen(items: _items)),
    );
    if (ids != null) run(() => api.orderAdminAlbum(_id, ids), 'Order saved.');
  }

  void _tags() => form(
    'Upload bib list',
    AdminForm(
      submit: 'Upload',
      intro: 'A CSV or Excel file with the photo file name first and its bib numbers second. It replaces the bibs of those photos.',
      fields: const [
        AdminField.file('file', 'File', extensions: ['csv', 'xlsx'], maxMb: 5),
      ],
      save: (v) async {
        final file = v['file'] as PlatformFile;
        final rows = photoBibRows(readSheet(file.name, file.bytes!));
        if (rows.isEmpty) {
          throw const InputProblem(
            'No rows found. Put the file name first and the bib numbers second.',
          );
        }
        final done = await api.tagAdminAlbum(_id, rows);
        final missing = asInt(done['notFoundCount']);
        final names = ((done['notFound'] as List?) ?? const []).take(3);
        return [
          '${asInt(done['tagged'])} photos tagged.',
          if (missing > 0)
            '$missing not found in this album, such as ${names.join(', ')}.',
        ].join(' ');
      },
    ),
    'Photos tagged.',
  );
}

/// Edit, hide and delete: the same for photos, videos, community posts and press files.
List<AdminAction> _itemActions(
  AdminState state,
  Json i, {
  bool bibs = false,
  bool handle = false,
  bool section = false,
}) {
  final id = '${i['id']}';
  final name = '${i['title'] ?? i['originalName'] ?? 'this'}';
  return [
    adminAction(
      'Delete',
      () => state.confirmRun(
        'Delete "$name"?',
        'This cannot be undone. Hide it instead if you may need it again.',
        'Delete',
        () => state.api.deleteAdminItem(id),
        'Deleted.',
      ),
    ),
    adminAction(
      _live(i) ? 'Hide' : 'Show',
      () => state.run(
        () => state.api.updateAdminItem(id, {
          'status': _live(i) ? 'HIDDEN' : 'PUBLISHED',
        }),
        _live(i) ? 'Hidden.' : 'It is live.',
      ),
    ),
    adminAction(
      'Edit',
      () => state.form(
        'Edit',
        AdminForm(
          submit: 'Save',
          fields: [
            AdminField(
              'title',
              'Title',
              min: i['title'] == null ? 0 : 2,
              max: 160,
              initial: i['title'],
            ),
            AdminField(
              'caption',
              'Caption (optional)',
              min: 0,
              max: 500,
              lines: 2,
              initial: i['caption'],
            ),
            if (handle)
              AdminField(
                'creatorHandle',
                'Creator, such as @name (optional)',
                min: 0,
                max: 80,
                initial: i['creatorHandle'],
              ),
            if (section)
              AdminField.choice(
                'section',
                'Shown under',
                _sections,
                initial: '${i['section'] ?? 'EVENT'}',
              ),
            if (bibs)
              AdminField(
                'bibNumbers',
                'Bib numbers in the photo',
                min: 0,
                max: 600,
                lines: 2,
                initial: ((i['bibNumbers'] as List?) ?? const []).join(', '),
                hint: 'Separate them with commas or spaces.',
              ),
          ],
          save: (v) => state.api.updateAdminItem(id, {
            for (final e in v.entries)
              e.key: e.key == 'bibNumbers' ? e.value : _orNull(e.value),
          }),
        ),
        'Saved.',
      ),
    ),
  ];
}

/// Sends photos one after another, so a slow connection or one bad file does not lose the rest.
class _UploadDialog extends StatefulWidget {
  final String albumId;
  final List<PlatformFile> files;
  const _UploadDialog({required this.albumId, required this.files});

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  int _done = 0;
  bool _stopped = false, _finished = false;
  final List<String> _failed = [];

  @override
  void initState() {
    super.initState();
    _send();
  }

  Future<void> _send() async {
    for (final f in widget.files) {
      if (_stopped || !mounted) break;
      try {
        if (f.size > 15 << 20) {
          throw const InputProblem('larger than 15 MB');
        }
        await ApiClient().uploadFile(
          'admin/content/albums/${widget.albumId}/photos',
          await File(f.path!).readAsBytes(),
          f.name,
        );
      } catch (e) {
        _failed.add('${f.name}: ${errorText(e)}');
      }
      if (mounted) setState(() => _done++);
    }
    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _finished,
    child: AlertDialog(
      scrollable: true,
      title: Text(
        _finished
            ? '${_done - _failed.length} photos added'
            : 'Adding photo ${_done + 1 > widget.files.length ? _done : _done + 1} of ${widget.files.length}',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_finished)
            LinearProgressIndicator(value: _done / widget.files.length),
          if (_failed.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Not added:\n${_failed.join('\n')}'),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _finished
              ? () => Navigator.pop(context)
              : _stopped
              ? null
              : () => setState(() => _stopped = true),
          child: Text(
            _finished
                ? 'Close'
                : _stopped
                ? 'Stopping...'
                : 'Stop',
          ),
        ),
      ],
    ),
  );
}

/// Drag photos into the order visitors see.
class _OrderScreen extends StatefulWidget {
  final List<Json> items;
  const _OrderScreen({required this.items});

  @override
  State<_OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<_OrderScreen> {
  late final _items = [...widget.items];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Change order'),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context, [for (final i in _items) '${i['id']}']),
          child: const Text('Save'),
        ),
      ],
    ),
    body: ReorderableListView.builder(
      itemCount: _items.length,
      onReorderItem: (from, to) =>
          setState(() => _items.insert(to, _items.removeAt(from))),
      itemBuilder: (_, i) {
        final item = _items[i];
        final image = '${item['thumbnailUrl'] ?? item['url'] ?? ''}';
        return ListTile(
          key: ValueKey(item['id']),
          leading: image.startsWith('http')
              ? Image.network(
                  image,
                  width: 56,
                  height: 40,
                  fit: BoxFit.cover,
                  cacheWidth: 168,
                  errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                )
              : const Icon(Icons.image_outlined),
          title: Text(
            '${item['title'] ?? item['originalName'] ?? 'Photo ${i + 1}'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: ReorderableDragStartListener(
            index: i,
            child: const Icon(Icons.drag_handle_rounded),
          ),
        );
      },
    ),
  );
}

/// Videos, posts by creators and the press kit.
class AdminMediaTab extends StatefulWidget {
  const AdminMediaTab({super.key});

  @override
  State<AdminMediaTab> createState() => _AdminMediaTabState();
}

class _AdminMediaTabState extends AdminState<AdminMediaTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      _section(
        'videos',
        'Videos',
        'No videos yet',
        actions: [
          adminAction('Add a link', _videoLink, primary: true),
          adminAction('Upload a video', _videoFile),
        ],
      ),
      _section(
        'community',
        'Community posts',
        'No community posts yet',
        actions: [
          adminAction('Add a link', _postLink, primary: true),
          adminAction('Upload a photo', _postFile),
        ],
      ),
      _section(
        'press-kit',
        'Press kit',
        'No press files yet',
        actions: [adminAction('Add a file', _pressFile, primary: true)],
      ),
    ],
  );

  AdminSection _section(
    String kind,
    String label,
    String empty, {
    required List<AdminAction> actions,
  }) => AdminSection(
    label: label,
    load: () => api.getAdminItems(kind),
    empty: empty,
    searchHint: 'Title or caption',
    search: (i) => [i['title'], i['caption'], i['creatorHandle']],
    filters: {'All': (_) => true, 'Live': _live, 'Not live': (i) => !_live(i)},
    actions: actions,
    card: (i) => AdminCard(
      title: '${i['title'] ?? i['originalName'] ?? 'File'}',
      status: _status(i),
      statusColor: _color(i),
      image: '${i['thumbnailUrl'] ?? (i['kind'] == 'IMAGE' ? i['url'] : '')}',
      facts: adminFacts([
        if (kind == 'videos') _sections[i['section']],
        i['creatorHandle'],
        if (i['embedProvider'] != null) adminLabel(i['embedProvider']),
        if (i['bytes'] is num)
          '${((i['bytes'] as num) / (1 << 20)).toStringAsFixed(1)} MB',
        formatInstant(i['createdAt']),
      ]),
      body: '${i['caption'] ?? ''}',
      actions: [
        ..._itemActions(
          this,
          i,
          handle: kind == 'community',
          section: kind == 'videos',
        ),
        adminAction('Open', () => _openLink('${i['url']}')),
      ],
    ),
  );

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showSnack(context, 'This cannot be opened.', error: true);
    }
  }

  static const _title = AdminField('title', 'Title', min: 2, max: 160);
  static const _caption = AdminField(
    'caption',
    'Caption (optional)',
    min: 0,
    max: 500,
    lines: 2,
  );
  static const _creator = AdminField(
    'creatorHandle',
    'Creator, such as @name (optional)',
    min: 0,
    max: 80,
  );
  static const _where = AdminField.choice(
    'section',
    'Shown under',
    _sections,
    initial: 'EVENT',
  );
  static AdminField _url(String hint) => AdminField(
    'url',
    'Link',
    min: 8,
    max: 1000,
    pattern: r'^https?://\S+$',
    problem: 'Start with https://',
    hint: hint,
  );

  /// Sends the chosen file with the other values as form fields.
  Future<Object?> _upload(String path, Json v, [Json extra = const {}]) {
    final file = v['file'] as PlatformFile;
    return api.uploadFile(
      'admin/content/$path',
      file.bytes!,
      file.name,
      fields: {
        for (final e in {...v, ...extra}.entries)
          if (e.key != 'file' && '${e.value ?? ''}'.isNotEmpty)
            e.key: '${e.value}',
      },
    );
  }

  void _videoLink() => form(
    'Add a video link',
    AdminForm(
      submit: 'Add video',
      fields: [
        _url('From YouTube, Vimeo or Cloudflare Stream.'),
        _title,
        _where,
        _caption,
      ],
      save: (v) => api.addAdminLink('videos', v),
    ),
    'Video added.',
  );

  void _videoFile() => form(
    'Upload a video',
    AdminForm(
      submit: 'Upload',
      intro: 'Up to 60 MB. Use a link for longer videos.',
      fields: const [
        AdminField.file(
          'file',
          'Video',
          extensions: ['mp4', 'webm'],
          maxMb: 60,
        ),
        _title,
        _where,
        _caption,
      ],
      save: (v) => _upload('videos/upload', v),
    ),
    'Video added.',
  );

  void _postLink() => form(
    'Add a post',
    AdminForm(
      submit: 'Add post',
      fields: [
        _url('The post on Instagram, YouTube or another site.'),
        const AdminField.choice('kind', 'Type', {
          'IMAGE': 'Photo',
          'VIDEO': 'Video',
        }, initial: 'IMAGE'),
        _title,
        _creator,
        _caption,
      ],
      save: (v) => api.addAdminLink('community', v),
    ),
    'Post added.',
  );

  void _postFile() => form(
    'Upload a photo',
    AdminForm(
      submit: 'Upload',
      intro: 'Only use photos that the creator allowed you to share.',
      fields: const [
        AdminField.file('file', 'Photo', extensions: _pictures, maxMb: 15),
        _title,
        _creator,
        _caption,
      ],
      save: (v) =>
          _upload('community/upload', v, const {'status': 'PUBLISHED'}),
    ),
    'Photo added.',
  );

  void _pressFile() => form(
    'Add a press file',
    AdminForm(
      submit: 'Upload',
      intro: 'Logos, fact sheets and photos. PDF or ZIP up to 25 MB.',
      fields: const [
        AdminField.file(
          'file',
          'File',
          extensions: ['pdf', 'zip', ..._pictures],
          maxMb: 25,
        ),
        _title,
        _caption,
      ],
      save: (v) {
        final file = v['file'] as PlatformFile;
        if (_pictures.contains(file.extension?.toLowerCase()) &&
            file.size > 15 << 20) {
          throw const InputProblem('Choose a picture up to 15 MB.');
        }
        return _upload('press-kit', v);
      },
    ),
    'File added.',
  );
}

/// Press releases: write, add a cover and a file, publish now or later.
class AdminPressTab extends StatefulWidget {
  const AdminPressTab({super.key});

  @override
  State<AdminPressTab> createState() => _AdminPressTabState();
}

class _AdminPressTabState extends AdminState<AdminPressTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Press releases',
        load: api.getAdminPress,
        empty: 'No press releases yet',
        searchHint: 'Title or summary',
        search: (r) => [r['title'], r['summary']],
        filters: {
          'All': (_) => true,
          'Live': (r) => _live(r) && !_scheduled(r),
          'Scheduled': _scheduled,
          'Not live': (r) => !_live(r),
        },
        actions: [adminAction('Write a release', _edit, primary: true)],
        card: _release,
      ),
    ],
  );

  Widget _release(Json r) {
    final id = '${r['id']}';
    return AdminCard(
      title: '${r['title']}',
      status: _status(r),
      statusColor: _color(r),
      image: '${r['coverUrl'] ?? ''}',
      facts: adminFacts([
        if (_live(r) && !_scheduled(r)) formatInstant(r['publishedAt']),
        if (r['attachmentName'] != null) 'File: ${r['attachmentName']}',
        if (r['updatedByEmail'] != null) 'Edited by ${r['updatedByEmail']}',
      ]),
      body: '${r['summary'] ?? ''}',
      actions: [
        adminAction(
          'Delete',
          () => confirmRun(
            'Delete "${r['title']}"?',
            'This cannot be undone.',
            'Delete',
            () => api.deleteAdminPress(id),
            'Press release deleted.',
          ),
        ),
        adminAction('Files', () => _files(r)),
        adminAction('Edit', () => _open(r)),
        if (_live(r))
          adminAction(
            'Hide',
            () => run(
              () => api.setAdminPressStatus(id, 'HIDDEN'),
              'Press release hidden.',
            ),
          )
        else
          adminAction('Publish', () => _publish(r), primary: true),
      ],
    );
  }

  void _publish(Json r) => form(
    'Publish "${r['title']}"',
    AdminForm(
      submit: 'Publish',
      fields: const [
        AdminField.dateTime(
          'at',
          'Go live at (India time)',
          hint: 'Leave empty to publish now. A later time schedules it.',
        ),
      ],
      save: (v) async {
        final at = v['at'] as String?;
        await api.setAdminPressStatus('${r['id']}', 'PUBLISHED', at);
        return at != null && DateTime.parse(at).isAfter(DateTime.now())
            ? 'Scheduled for ${formatInstant(at)}.'
            : 'Press release is live.';
      },
    ),
    'Press release is live.',
  );

  /// The list has no text, so it is fetched before editing.
  Future<void> _open(Json r) async {
    Json? full;
    await runWithSnack(context, () async {
      full = await api.getAdminPressRelease('${r['id']}');
    });
    if (full != null && mounted) _edit(full);
  }

  void _edit([Json? r]) => form(
    r == null ? 'Write a release' : 'Edit release',
    AdminForm(
      submit: r == null ? 'Save as draft' : 'Save',
      intro: r != null && _live(r) ? 'Changes are live straight away.' : null,
      fields: [
        AdminField('title', 'Title', min: 5, max: 200, initial: r?['title']),
        AdminField(
          'summary',
          'Summary',
          min: 10,
          max: 500,
          lines: 2,
          initial: r?['summary'],
        ),
        AdminField(
          'body',
          'Text',
          max: 50000,
          lines: 8,
          initial: r?['body'],
          hint: 'Leave an empty line between paragraphs.',
        ),
        if (r != null)
          AdminField(
            'slug',
            'Web address',
            min: 3,
            max: 140,
            initial: r['slug'],
            pattern: r'^[a-z0-9]+(-[a-z0-9]+)*$',
            problem: 'Use small letters, numbers and single dashes',
            hint: 'Links shared earlier stop working when you change it.',
          ),
      ],
      save: (v) {
        if (r == null) return api.createAdminPress(v);
        return api.updateAdminPress(
          '${r['id']}',
          {...v}..removeWhere((k, x) => k == 'slug' && x == r['slug']),
        );
      },
    ),
    r == null ? 'Saved as a draft.' : 'Press release saved.',
  );

  void _files(Json r) {
    final id = '${r['id']}';
    final cover = r['coverUrl'] != null;
    final attachment = r['attachmentName'] != null;
    bool uploads(Json v, String what) => v['what'] == what;
    form(
      'Files of "${r['title']}"',
      AdminForm(
        submit: 'Save',
        fields: [
          AdminField.choice('what', 'What to change', {
            'cover': cover ? 'Replace the cover photo' : 'Add a cover photo',
            'attachment': attachment
                ? 'Replace the attached file'
                : 'Attach a file',
            if (cover) '-cover': 'Remove the cover photo',
            if (attachment) '-attachment': 'Remove the attached file',
          }, initial: 'cover'),
          AdminField.file(
            'photo',
            'Cover photo',
            extensions: _pictures,
            maxMb: 15,
            when: (v) => uploads(v, 'cover'),
          ),
          AdminField.file(
            'file',
            'File, usually the PDF',
            extensions: const ['pdf', 'zip', ..._pictures],
            maxMb: 25,
            when: (v) => uploads(v, 'attachment'),
          ),
        ],
        save: (v) {
          final what = '${v['what']}';
          if (what.startsWith('-')) {
            return api.deleteAdminPressFile(id, what.substring(1));
          }
          final file = (v['photo'] ?? v['file']) as PlatformFile;
          return api.uploadFile(
            'admin/content/press/$id/$what',
            file.bytes!,
            file.name,
          );
        },
      ),
      'Files saved.',
    );
  }
}

const _cmsSections = {
  'HOMEPAGE': 'Home page',
  'EXPO': 'Expo',
  'RACE_DAY': 'Race day',
  'FAQ': 'Questions and answers',
  'ANNOUNCEMENT': 'Announcement',
  'GENERAL': 'General',
};

/// Blocks of text kept for the website.
class AdminCmsTab extends StatefulWidget {
  const AdminCmsTab({super.key});

  @override
  State<AdminCmsTab> createState() => _AdminCmsTabState();
}

class _AdminCmsTabState extends AdminState<AdminCmsTab> {
  List<Json> _blocks = const [];

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Site text',
        load: () async => _blocks = await api.getAdminCms(),
        empty: 'No text blocks yet',
        note: 'These are saved for later use. The website and app do not show them yet.',
        searchHint: 'Title, key or text',
        search: (r) => [r['title'], r['slug'], r['content']],
        actions: [adminAction('Add text', _edit, primary: true)],
        card: (r) => AdminCard(
          title: '${r['title']}',
          status: r['isPublished'] == true ? 'Published' : 'Draft',
          facts: adminFacts([
            _cmsSections[r['section']],
            r['slug'],
            formatInstant(r['updatedAt']),
          ]),
          body: '${r['content'] ?? ''}'.length > 300
              ? '${'${r['content']}'.substring(0, 300)}...'
              : '${r['content'] ?? ''}',
          actions: [
            adminAction(
              r['isPublished'] == true ? 'Make a draft' : 'Publish',
              () => run(
                () => api.saveAdminCms({
                  for (final k in ['slug', 'title', 'section', 'content'])
                    k: r[k],
                  'isPublished': r['isPublished'] != true,
                }),
                'Saved.',
              ),
            ),
            adminAction('Edit', () => _edit(r)),
          ],
        ),
      ),
    ],
  );

  void _edit([Json? r]) => form(
    r == null ? 'Add text' : 'Edit ${r['slug']}',
    AdminForm(
      submit: 'Save',
      fields: [
        if (r == null)
          const AdminField(
            'slug',
            'Key',
            max: 80,
            pattern: r'^[a-z0-9-]+$',
            problem: 'Use small letters, numbers and dashes',
            hint: 'It cannot be changed later.',
          ),
        AdminField('title', 'Title', max: 160, initial: r?['title']),
        AdminField.choice(
          'section',
          'Part of the site',
          _cmsSections,
          initial: '${r?['section'] ?? 'GENERAL'}',
        ),
        AdminField(
          'content',
          'Text',
          max: 20000,
          lines: 6,
          initial: r?['content'],
        ),
        AdminField.toggle(
          'isPublished',
          'Published',
          initial: r?['isPublished'] == true,
        ),
      ],
      save: (v) {
        // Saving an existing key would replace that text without asking.
        if (r == null && _blocks.any((b) => b['slug'] == v['slug'])) {
          throw const InputProblem('This key is already used.');
        }
        return api.saveAdminCms({if (r != null) 'slug': r['slug'], ...v});
      },
    ),
    'Text saved.',
  );
}
