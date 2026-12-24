import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../widgets/ui.dart';

/// A cropped picture from the server, with an icon while there is none.
class MediaThumb extends StatelessWidget {
  final String? url;
  final IconData fallback;
  const MediaThumb(this.url, {super.key, this.fallback = Icons.image_outlined});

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
      cacheWidth: 800,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

/// One square of a photo grid; opens the viewer at that photo.
class PhotoTile extends StatelessWidget {
  final List<Map<String, dynamic>> photos;
  final int index;
  const PhotoTile({super.key, required this.photos, required this.index});

  @override
  Widget build(BuildContext context) {
    final p = photos[index];
    return Semantics(
      button: true,
      label: '${p['title'] ?? 'Photo ${index + 1}'}',
      child: GestureDetector(
        onTap: () => openPhotos(context, photos, index),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: MediaThumb((p['thumbnailUrl'] ?? p['url']) as String?),
        ),
      ),
    );
  }
}

/// A grid of photos inside a page that scrolls by itself.
class PhotoGrid extends StatelessWidget {
  final List<Map<String, dynamic>> photos;
  const PhotoGrid({super.key, required this.photos});

  static const delegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 140,
    mainAxisSpacing: 4,
    crossAxisSpacing: 4,
  );

  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    gridDelegate: delegate,
    itemCount: photos.length,
    itemBuilder: (_, i) => PhotoTile(photos: photos, index: i),
  );
}

void openPhotos(
  BuildContext context,
  List<Map<String, dynamic>> photos,
  int index,
) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => PhotoViewer(photos: photos, initial: index),
  ),
);

/// Full-screen photos: swipe between them, pinch to zoom, open the original to save it.
class PhotoViewer extends StatefulWidget {
  final List<Map<String, dynamic>> photos;
  final int initial;
  const PhotoViewer({super.key, required this.photos, required this.initial});

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _openOriginal() async {
    final uri = Uri.tryParse('${widget.photos[_index]['url'] ?? ''}');
    var ok = false;
    try {
      ok =
          uri != null &&
          uri.hasScheme &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      showSnack(context, 'Could not open this photo.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.photos[_index];
    final caption = '${p['caption'] ?? p['title'] ?? ''}';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${_index + 1} of ${widget.photos.length}',
          style: const TextStyle(fontSize: 16, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Open full size',
            onPressed: _openOriginal,
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.photos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      '${widget.photos[i]['url']}',
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  caption,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
