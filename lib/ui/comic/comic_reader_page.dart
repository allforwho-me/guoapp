import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../widgets/status_view.dart';

class ComicReaderPage extends StatefulWidget {
  const ComicReaderPage({
    super.key,
    required this.client,
    required this.albumId,
    required this.chapterId,
    required this.title,
    this.chapters = const [],
    this.initialPage = 0,
  });

  final JmClient client;
  final String albumId;
  final String chapterId;
  final String title;
  final List<ComicChapterLink> chapters;
  final int initialPage;

  @override
  State<ComicReaderPage> createState() => _ComicReaderPageState();
}

class _ComicReaderPageState extends State<ComicReaderPage> {
  late final PageController _pages = PageController(
    initialPage: widget.initialPage,
  );
  late Future<ComicChapter> _chapter = widget.client.chapter(
    widget.chapterId,
    albumId: widget.albumId,
  );
  var _index = 0;
  var _chrome = true;

  @override
  void initState() {
    super.initState();
    _index = widget.initialPage;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _remember(int page) async {
    await widget.client.store.remember(
      ComicProgress(
        albumId: widget.albumId,
        chapterId: widget.chapterId,
        page: page,
        title: widget.title,
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  void _openSibling(int delta) {
    final links = widget.chapters;
    final current = links.indexWhere((item) => item.id == widget.chapterId);
    final next = current + delta;
    if (current < 0 || next < 0 || next >= links.length) return;
    final chapter = links[next];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ComicReaderPage(
          client: widget.client,
          albumId: widget.albumId,
          chapterId: chapter.id,
          title: chapter.title.isEmpty ? widget.title : chapter.title,
          chapters: links,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _chrome
          ? AppBar(
              title: Text(widget.title, maxLines: 1),
              actions: [
                IconButton(
                  tooltip: '上一话',
                  onPressed: () => _openSibling(-1),
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                IconButton(
                  tooltip: '下一话',
                  onPressed: () => _openSibling(1),
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            )
          : null,
      body: FutureBuilder<ComicChapter>(
        future: _chapter,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final blocked = snapshot.error is ComicBlocked;
            return StatusView(
              icon: blocked ? Icons.block_rounded : Icons.cloud_off_rounded,
              title: blocked ? '这一话不显示' : '这一话没有加载出来',
              action: blocked ? null : '重试',
              onAction: blocked
                  ? null
                  : () => setState(() {
                      _chapter = widget.client.chapter(
                        widget.chapterId,
                        albumId: widget.albumId,
                      );
                    }),
            );
          }
          final chapter = snapshot.data;
          if (chapter == null) return const StatusView.loading();
          if (chapter.pages.isEmpty) {
            return const StatusView(
              icon: Icons.image_not_supported_outlined,
              title: '这一话没有页面',
            );
          }
          final start = _index.clamp(0, chapter.pages.length - 1);
          return Stack(
            children: [
              PageView.builder(
                controller: _pages,
                scrollDirection: Axis.vertical,
                itemCount: chapter.pages.length,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  unawaited(_remember(index));
                },
                itemBuilder: (context, index) => GestureDetector(
                  onTap: () => setState(() => _chrome = !_chrome),
                  child: ColoredBox(
                    color: Colors.black,
                    child: _PageImage(
                      client: widget.client,
                      url: chapter.pages[index],
                      scrambleId: chapter.scrambleId,
                      albumId: int.tryParse(chapter.albumId) ?? 0,
                    ),
                  ),
                ),
              ),
              if (_chrome)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          '${start + 1} / ${chapter.pages.length}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PageImage extends StatefulWidget {
  const _PageImage({
    required this.client,
    required this.url,
    required this.scrambleId,
    required this.albumId,
  });

  final JmClient client;
  final String url;
  final int scrambleId;
  final int albumId;

  @override
  State<_PageImage> createState() => _PageImageState();
}

class _PageImageState extends State<_PageImage> {
  late final Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() async {
    try {
      return await widget.client.loadImage(
        widget.url,
        scrambleId: widget.scrambleId,
        albumId: widget.albumId,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return const Center(
            child: Icon(Icons.broken_image_outlined, color: Colors.white54),
          );
        }
        return InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
          ),
        );
      },
    );
  }
}
