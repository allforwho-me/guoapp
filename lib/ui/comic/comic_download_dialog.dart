import 'dart:async';

import 'package:flutter/material.dart';

import '../../comic/comic_download.dart';
import '../../comic/jm_client.dart';

Future<void> showComicDownload(
  BuildContext context, {
  required JmClient client,
  required ComicBook book,
}) async {
  final result = await showDialog<ComicDownloadResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _ComicDownloadDialog(client: client, book: book),
  );
  if (!context.mounted || result == null) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final text = result.pages == 0
      ? '没有下载下来'
      : result.cancelled
      ? '已停止，保存了 ${result.pages} 页'
      : result.failed > 0
      ? '已保存 ${result.pages} 页，还有部分没有下下来'
      : '已保存 ${result.pages} 页';
  messenger?.showSnackBar(SnackBar(content: Text(text)));
}

class _ComicDownloadDialog extends StatefulWidget {
  const _ComicDownloadDialog({required this.client, required this.book});

  final JmClient client;
  final ComicBook book;

  @override
  State<_ComicDownloadDialog> createState() => _ComicDownloadDialogState();
}

class _ComicDownloadDialogState extends State<_ComicDownloadDialog> {
  final _cancel = ComicDownloadCancel();
  ComicDownloadTick? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final result = await downloadComic(
      client: widget.client,
      book: widget.book,
      cancel: _cancel,
      onTick: (tick) {
        if (mounted) setState(() => _tick = tick);
      },
    );
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final tick = _tick;
    final waiting = tick == null || tick.pageCount == 0;
    final title = tick == null
        ? '正在准备'
        : '${tick.chapterTitle}  ${tick.chapterIndex}/${tick.chapterCount}';
    return AlertDialog(
      title: const Text('正在下载'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: waiting || tick.pageCount == 0
                ? null
                : tick.pageDone / tick.pageCount,
          ),
          const SizedBox(height: 8),
          Text(waiting ? '正在读取章节' : '${tick.pageDone}/${tick.pageCount}'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _cancel.requested
              ? null
              : () => setState(() => _cancel.requested = true),
          child: Text(_cancel.requested ? '正在停止' : '取消'),
        ),
      ],
    );
  }
}
