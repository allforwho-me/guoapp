import 'package:flutter/material.dart';

import '../../comic/comic_download.dart';
import '../app_scope.dart';
import 'comic_context.dart';
import 'comic_download_dialog.dart';

/// Progress for a comic download that was sent to the background.
class ComicDownloadBanner extends StatelessWidget {
  const ComicDownloadBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final comic = ComicContext.maybeOf(context);
    if (comic == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: comic,
      builder: (context, _) {
        final task = comic.download;
        if (task == null || !task.background) return const SizedBox.shrink();
        final result = task.result;
        if (result != null) {
          if (!task.announced) {
            task.announced = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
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
        final detail = waiting
            ? '正在准备'
            : '${tick.chapterIndex}/${tick.chapterCount} 话 · ${tick.pageDone}/${tick.pageCount}';
        final form = AppScope.formFactorOf(context);
        final bottom =
            MediaQuery.viewPaddingOf(context).bottom +
            (form == FormFactor.phone ? 88 : 24);
        return Positioned(
          left: 16,
          right: 16,
          bottom: bottom,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context).colorScheme.inverseSurface,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => showComicDownload(
                context,
                client: task.client,
                book: task.book,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onInverseSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: waiting
                                ? null
                                : tick.pageDone / tick.pageCount,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            detail,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onInverseSurface
                                  .withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: comic.cancelDownload,
                      child: const Text('取消'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
