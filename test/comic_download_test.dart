import 'dart:io';

import 'package:duanju_app/comic/comic_download.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('download folder names stay safe and stable', () {
    expect(comicDownloadFolder('413329'), comicDownloadFolder('413329'));
    expect(comicDownloadFolder('a/b'), isNot(contains('/')));
    expect(comicDownloadFolder('a/b'), isNot(contains(r'\')));
    expect(comicDownloadFolder(''), isNot(contains('..')));
  });

  test(
    'a later chapter keeps the book title from the first full save',
    () async {
      final root = await Directory.systemTemp.createTemp('comic-download');
      addTearDown(() => root.delete(recursive: true));
      final library = ComicLibrary(root);
      const source = 'wnacg';
      const album = '413329';
      final folder = library.folderOf(source, album);
      await folder.create(recursive: true);
      final firstPage = File('${folder.path}/ch1/0001.img');
      await firstPage.parent.create(recursive: true);
      await firstPage.writeAsBytes(List<int>.filled(64, 1));
      await library.merge(
        source: source,
        albumId: album,
        title: '书名',
        author: '',
        coverFile: '',
        replaceTitle: true,
        chapter: ComicSavedChapter(
          id: '1',
          title: '第一话',
          sort: 1,
          files: [firstPage.path],
        ),
      );

      final secondPage = File('${folder.path}/ch2/0001.img');
      await secondPage.parent.create(recursive: true);
      await secondPage.writeAsBytes(List<int>.filled(64, 2));
      await library.merge(
        source: source,
        albumId: album,
        title: '第一话',
        author: '',
        coverFile: '',
        replaceTitle: false,
        chapter: ComicSavedChapter(
          id: '2',
          title: '第二话',
          sort: 2,
          files: [secondPage.path],
        ),
      );

      final saved = await library.find(source, album);
      expect(saved, isNotNull);
      expect(saved!.title, '书名');
      expect(saved.chapters.map((item) => item.id), ['1', '2']);
      expect(saved.localLibrary['2'], [Uri.file(secondPage.path).toString()]);

      final listed = await library.list(source);
      expect(listed, hasLength(1));
      await library.delete(source, album);
      expect(await library.list(source), isEmpty);
    },
  );

  test('downloaded books from every source are listed together', () async {
    final root = await Directory.systemTemp.createTemp('comic-download-all');
    addTearDown(() => root.delete(recursive: true));
    final library = ComicLibrary(root);
    for (final source in ['jmcomic', 'wnacg']) {
      final folder = library.folderOf(source, '1');
      final page = File('${folder.path}/ch/0001.img');
      await page.parent.create(recursive: true);
      await page.writeAsBytes(List<int>.filled(64, 3));
      await library.merge(
        source: source,
        albumId: '1',
        title: source,
        author: '',
        coverFile: '',
        replaceTitle: true,
        chapter: ComicSavedChapter(
          id: '1',
          title: '整本',
          sort: 1,
          files: [page.path],
        ),
      );
    }
    final all = await library.listAll();
    expect(all.map((book) => book.source).toSet(), {'jmcomic', 'wnacg'});
  });
}
