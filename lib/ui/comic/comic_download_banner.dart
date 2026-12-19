import 'package:flutter/material.dart';

import '../../comic/comic_controller.dart';
import '../../comic/comic_download.dart';
import 'comic_context.dart';
import 'comic_download_dialog.dart';

/// Compact progress chip for a comic download sent to the background.
class ComicDownloadBanner extends StatelessWidget {
  const ComicDownloadBanner({super.key});

  static const chipKey = Key('comic-download-banner');

  @override
  Widget build(BuildContext context) {
    final comic = ComicContext.maybeOf(context);
    if (comic == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: comic,
      builder: (context, _) {
        final task = comic.download;
        if (task == null || !task.background) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: task,
          builder: (context, _) => _chip(context, comic, task),
        );
      },
    );
  }

  Widget _chip(
    BuildContext context,
    ComicController comic,
    ComicDownloadTask task,
  ) {
    final result = task.result;
    if (result != null) {
      if (!task.announced) {
        task.announced = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger?.clearSnackBars();
          messenger?.showSnackBar(
            SnackBar(content: Text(comicDownloadMessage(result))),
          );
          comic.dismissDownload();
        });
      }
      return const SizedBox.shrink();
    }
    final tick = task.tick;
    final waiting = tick == null || tick.pageCount == 0;
    final title = task.book.title.trim().isEmpty
        ? '正在下载'
        : task.book.title.trim();
    final detail = waiting ? '正在准备' : '${tick.pageDone}/${tick.pageCount}';
    final scheme = Theme.of(context).colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom + 12;
    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, 12, bottom),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 228),
          child: Material(
            key: chipKey,
            elevation: 4,
            borderRadius: BorderRadius.circular(10),
            color: scheme.inverseSurface,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showComicDownload(
                context,
                client: task.client,
                book: task.book,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 148,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onInverseSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            minHeight: 3,
                            value: waiting
                                ? null
                                : tick.pageDone / tick.pageCount,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            detail,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onInverseSurface.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '取消',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      onPressed: comic.cancelDownload,
                      icon: Icon(
                        Icons.close,
                        size: 16,
                        color: scheme.onInverseSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
