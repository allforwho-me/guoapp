import 'dart:async';
import 'dart:io';

import 'package:duanju_app/comic/comic_controller.dart';
import 'package:duanju_app/comic/comic_download.dart';
import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/comic/jm_client.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/comic/comic_context.dart';
import 'package:duanju_app/ui/comic/comic_download_banner.dart';
import 'package:duanju_app/ui/comic/comic_download_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _MemoryStore extends ComicStore {
  _MemoryStore() : super(Directory.systemTemp);

  @override
  Future<String> selected() async => '';

  @override
  Future<void> saveSelected(String id) async {}

  @override
  Future<List<ComicFavorite>> favorites() async => const [];

  @override
  Future<List<ComicProgress>> progress() async => const [];
}

void main() {
  testWidgets('后台 keeps the comic download running', (tester) async {
    final gate = Completer<void>();
    final comic = ComicController(
      openStore: () async => _MemoryStore(),
      downloadRunner: ({required client, required book, cancel, onTick}) async {
        onTick?.call(
          const ComicDownloadTick(
            chapterTitle: '整本',
            chapterIndex: 1,
            chapterCount: 1,
            pageDone: 1,
            pageCount: 4,
          ),
        );
        await gate.future;
        return ComicDownloadResult(
          pages: 4,
          failed: 0,
          cancelled: cancel?.requested ?? false,
        );
      },
    );
    final client = JmClient(
      store: _MemoryStore(),
      repository: FakeRepository(),
      source: 'wnacg',
    );
    addTearDown(comic.dispose);
    addTearDown(() {
      try {
        client.close();
      } catch (_) {}
    });
    const book = ComicBook(
      id: '1',
      title: '示例',
      author: '',
      tags: [],
      cover: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: FakeRepository(),
          formFactor: FormFactor.window,
          child: ComicContext(controller: comic, child: child!),
        ),
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showComicDownload(
                    context,
                    client: client,
                    book: book,
                  ),
                  child: const Text('下载'),
                ),
              ),
              const ComicDownloadBanner(),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('下载'));
    await tester.pump();
    expect(find.text('后台'), findsOneWidget);
    expect(find.textContaining('1/4'), findsWidgets);

    await tester.tap(find.text('后台'));
    await tester.pump();
    expect(find.text('后台'), findsNothing);
    expect(comic.download?.running, isTrue);
    expect(comic.download?.background, isTrue);
    expect(comic.download?.cancel.requested, isFalse);
    expect(find.textContaining('1/4'), findsOneWidget);

    expect(find.text('已转到后台，下载还在继续'), findsOneWidget);
    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('已保存 4 页'), findsOneWidget);
    expect(comic.download, isNull);
  });
}
