import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../comic/blocklist.dart';
import '../../comic/comic_download.dart';
import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../app_scope.dart';
import '../shell/app_shell.dart';
import '../widgets/status_view.dart';
import 'comic_download_dialog.dart';
import 'comic_reader_page.dart';

class ComicDetailPage extends StatefulWidget {
  const ComicDetailPage({
    super.key,
    required this.client,
    required this.book,
    this.saved,
  });

  final JmClient client;
  final ComicBook book;
  final ComicSavedBook? saved;

  @override
  State<ComicDetailPage> createState() => _ComicDetailPageState();
}

class _ComicDetailPageState extends State<ComicDetailPage> {
  late Future<ComicBook> _detail = widget.saved == null
      ? widget.client.album(widget.book.id)
      : Future.value(widget.saved!.toBook());
  var _saved = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSaved());
  }

  Future<void> _loadSaved() async {
    final rows = await widget.client.store.favorites();
    if (!mounted) return;
    setState(
      () => _saved = rows.any(
        (row) => row.id == widget.book.id && row.source == widget.client.source,
      ),
    );
  }

  Future<void> _toggle(ComicBook book) async {
    final on = !_saved;
    await widget.client.store.setFavorite(
      ComicFavorite(
        id: book.id,
        title: book.title,
        author: book.author,
        cover: book.cover,
        tags: book.tags,
        at: DateTime.now().millisecondsSinceEpoch,
        source: widget.client.source,
      ),
      on,
    );
    if (!mounted) return;
    setState(() => _saved = on);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title, maxLines: 1),
        actions: [
          if (AppScope.followComicAllowedOf(context))
            IconButton(
              tooltip: _saved ? '取消收藏' : '收藏',
              onPressed: () => unawaited(_toggle(widget.book)),
              icon: Icon(
                _saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              ),
            ),
        ],
      ),
      body: FutureBuilder<ComicBook>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final blocked = snapshot.error is ComicBlocked;
            return StatusView(
              icon: blocked ? Icons.block_rounded : Icons.cloud_off_rounded,
              title: blocked ? '这本书不显示' : '章节没有加载出来',
              action: blocked ? null : '重试',
              onAction: blocked
                  ? null
                  : () => setState(() {
                      _detail = widget.client.album(widget.book.id);
                    }),
            );
          }
          final book = snapshot.data;
          if (book == null) return const StatusView.loading();
          final chapters = book.chapters.isEmpty
              ? [ComicChapterLink(id: book.id, title: book.title, sort: 1)]
              : book.chapters;
          final tags = [
            for (final tag in book.tags)
              if (!comicBlocked([tag])) tag,
          ];
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: chapters.length + 1,
            separatorBuilder: (_, index) => index == 0
                ? const SizedBox(height: 8)
                : const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _Heading(
                  client: widget.client,
                  book: book,
                  tags: tags,
                  saved: _saved,
                  onFavorite: AppScope.followComicAllowedOf(context)
                      ? () => unawaited(_toggle(book))
                      : null,
                  onDownload:
                      widget.saved == null &&
                          AppScope.followComicAllowedOf(context)
                      ? () => unawaited(
                          showComicDownload(
                            context,
                            client: widget.client,
                            book: book,
                          ),
                        )
                      : null,
                  onDelete:
                      widget.saved == null ||
                          !AppScope.followComicAllowedOf(context)
                      ? null
                      : () => unawaited(_deleteSaved()),
                  onTag: (tag) => Navigator.of(context).pop(tag),
                );
              }
              final chapter = chapters[index - 1];
              return ListTile(
                title: Text(
                  chapter.title.isEmpty ? '第${chapter.sort}话' : chapter.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => openPage(
                  context,
                  (_) => ComicReaderPage(
                    client: widget.client,
                    albumId: book.id,
                    chapterId: chapter.id,
                    title: chapter.title.isEmpty ? book.title : chapter.title,
                    chapters: chapters,
                    localLibrary: widget.saved?.localLibrary,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _deleteSaved() async {
    final saved = widget.saved;
    if (saved == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除下载'),
        content: const Text('这本已下载的漫画会从本机删掉。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ComicLibrary(
      widget.client.store.downloads,
    ).delete(saved.source, saved.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }
}

class _Heading extends StatelessWidget {
  const _Heading({
    required this.client,
    required this.book,
    required this.tags,
    required this.saved,
    required this.onFavorite,
    required this.onDownload,
    required this.onDelete,
    required this.onTag,
  });

  final JmClient client;
  final ComicBook book;
  final List<String> tags;
  final bool saved;
  final VoidCallback? onFavorite;
  final VoidCallback? onDownload;
  final VoidCallback? onDelete;
  final ValueChanged<String> onTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 92,
                  height: 124,
                  child: ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: _DetailCover(client: client, url: book.cover),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title, style: theme.textTheme.titleMedium),
                    if (book.author.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(book.author, style: theme.textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (onFavorite != null)
                          FilledButton.tonalIcon(
                            onPressed: onFavorite,
                            icon: Icon(
                              saved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                            ),
                            label: Text(saved ? '已收藏' : '收藏'),
                          ),
                        if (onDownload != null)
                          FilledButton.tonalIcon(
                            onPressed: onDownload,
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('下载'),
                          ),
                        if (onDelete != null)
                          FilledButton.tonalIcon(
                            onPressed: onDelete,
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('删除下载'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('标签', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tags)
                  ActionChip(label: Text(tag), onPressed: () => onTag(tag)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailCover extends StatefulWidget {
  const _DetailCover({required this.client, required this.url});

  final JmClient client;
  final String url;

  @override
  State<_DetailCover> createState() => _DetailCoverState();
}

class _DetailCoverState extends State<_DetailCover> {
  late final Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() async {
    if (widget.url.isEmpty) return null;
    try {
      return await widget.client.loadCover(widget.url);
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
          return const Center(child: Icon(Icons.menu_book_outlined));
        }
        return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
      },
    );
  }
}
