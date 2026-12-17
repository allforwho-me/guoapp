import 'package:flutter/material.dart';

import '../../comic/comic_controller.dart';
import '../../comic/comic_download.dart';
import '../../comic/jm_client.dart';
import 'comic_context.dart';

Future<void> showComicDownload(
  BuildContext context, {
  required JmClient client,
  required ComicBook book,
}) async {
  final comic = ComicContext.of(context);
  final current = comic.download;
  if (current == null || !current.running) comic.startDownload(client, book);
  comic.showDownload();
  final background = await showDialog<bool>(
    context: context,
    useRootNavigator: false,
    barrierDismissible: false,
    builder: (context) => const _ComicDownloadDialog(),
  );
  final task = comic.download;
  if (task != null && task.running && (background == true || task.background)) {
    if (!task.background) comic.moveDownloadToBackground();
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(const SnackBar(content: Text('已转到后台，下载还在继续')));
    }
    return;
  }
  if (!context.mounted) return;
  _announce(context, comic);
}

void _announce(BuildContext context, ComicController comic) {
  final task = comic.download;
  final result = task?.result;
  if (task == null || result == null || task.announced) return;
  task.announced = true;
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(comicDownloadMessage(result))));
  comic.dismissDownload();
}

class _ComicDownloadDialog extends StatelessWidget {
  const _ComicDownloadDialog();

  @override
  Widget build(BuildContext context) {
    final comic = ComicContext.of(context);
    final shown = comic.download;
    if (shown == null) {
      return const AlertDialog(title: Text('正在下载'));
    }
    return ListenableBuilder(
      listenable: shown,
      builder: (context, _) => _dialog(context, comic, shown),
    );
  }

  Widget _dialog(
    BuildContext context,
    ComicController comic,
    ComicDownloadTask shown,
  ) {
    final result = shown.result;
    if (result != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final navigator = Navigator.of(context);
        if (navigator.canPop()) navigator.pop(false);
      });
    }
    final tick = shown.tick;
    final waiting = tick == null || tick.pageCount == 0;
    final title = tick == null
        ? '正在准备'
        : '${tick.chapterTitle}  ${tick.chapterIndex}/${tick.chapterCount}';
    final bookTitle = shown.book.title.trim();
    return AlertDialog(
      title: Text(bookTitle.isEmpty ? '正在下载' : bookTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: waiting ? null : tick.pageDone / tick.pageCount,
          ),
          const SizedBox(height: 8),
          Text(waiting ? '正在读取章节' : '${tick.pageDone}/${tick.pageCount}'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: shown.running
              ? () {
                  comic.moveDownloadToBackground();
                  Navigator.of(context).pop(true);
                }
              : null,
          child: const Text('后台'),
        ),
        TextButton(
          onPressed: !shown.running || shown.cancel.requested
              ? null
              : comic.cancelDownload,
          child: Text(shown.cancel.requested ? '正在停止' : '取消'),
        ),
      ],
    );
  }
}
