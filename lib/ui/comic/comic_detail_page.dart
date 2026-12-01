import 'package:flutter/material.dart';

import '../../comic/jm_client.dart';
import '../shell/app_shell.dart';
import '../widgets/status_view.dart';
import 'comic_reader_page.dart';

class ComicDetailPage extends StatefulWidget {
  const ComicDetailPage({super.key, required this.client, required this.book});

  final JmClient client;
  final ComicBook book;

  @override
  State<ComicDetailPage> createState() => _ComicDetailPageState();
}

class _ComicDetailPageState extends State<ComicDetailPage> {
  late Future<ComicBook> _detail = widget.client.album(widget.book.id);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.book.title, maxLines: 1)),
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
              ? [
                  ComicChapterLink(
                    id: book.id,
                    title: book.title,
                    sort: 1,
                  ),
                ]
              : book.chapters;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: chapters.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final chapter = chapters[index];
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
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
