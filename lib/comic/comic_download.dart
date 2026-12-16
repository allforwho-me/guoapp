import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;

import 'blocklist.dart';
import 'comic_store.dart';
import 'jm_client.dart';

/// Folder name for one album or chapter id. Stable, and safe as a path segment.
String comicDownloadFolder(String id) {
  final safe = id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  final stem = safe.isEmpty
      ? 'book'
      : (safe.length > 40 ? safe.substring(0, 40) : safe);
  final hash = md5.convert(utf8.encode(id)).toString().substring(0, 8);
  return '${stem}_$hash';
}

class ComicDownloadTick {
  const ComicDownloadTick({
    required this.chapterTitle,
    required this.chapterIndex,
    required this.chapterCount,
    required this.pageDone,
    required this.pageCount,
  });

  final String chapterTitle;
  final int chapterIndex;
  final int chapterCount;
  final int pageDone;
  final int pageCount;
}

class ComicDownloadCancel {
  var requested = false;
}

class ComicDownloadResult {
  const ComicDownloadResult({
    required this.pages,
    required this.failed,
    required this.cancelled,
  });

  final int pages;
  final int failed;
  final bool cancelled;
}

class ComicSavedChapter {
  const ComicSavedChapter({
    required this.id,
    required this.title,
    required this.sort,
    required this.files,
  });

  final String id;
  final String title;
  final int sort;

  /// Absolute paths of the page files, in reading order.
  final List<String> files;

  ComicChapterLink get link =>
      ComicChapterLink(id: id, title: title, sort: sort);
}

class ComicSavedBook {
  const ComicSavedBook({
    required this.source,
    required this.id,
    required this.title,
    required this.author,
    required this.coverFile,
    required this.directory,
    required this.chapters,
    required this.at,
  });

  final String source;
  final String id;
  final String title;
  final String author;
  final String coverFile;
  final String directory;
  final List<ComicSavedChapter> chapters;
  final int at;

  ComicBook toBook() {
    return ComicBook(
      id: id,
      title: title,
      author: author,
      tags: const [],
      cover: coverFile.isEmpty ? '' : Uri.file(coverFile).toString(),
      chapters: [for (final chapter in chapters) chapter.link],
    );
  }

  Map<String, List<String>> get localLibrary => {
    for (final chapter in chapters)
      chapter.id: [for (final file in chapter.files) Uri.file(file).toString()],
  };
}

class ComicLibrary {
  ComicLibrary(this.root);

  final Directory root;

  Directory folderOf(String source, String albumId) {
    return Directory(
      path.join(
        root.path,
        comicDownloadFolder(source),
        comicDownloadFolder(albumId),
      ),
    );
  }

  Future<List<ComicSavedBook>> listAll() async {
    if (!await root.exists()) return const [];
    final books = <ComicSavedBook>[];
    await for (final sourceDir in root.list()) {
      if (sourceDir is! Directory) continue;
      await for (final albumDir in sourceDir.list()) {
        if (albumDir is! Directory) continue;
        final book = await _read(albumDir);
        if (book != null && book.chapters.isNotEmpty) books.add(book);
      }
    }
    books.sort((a, b) => b.at.compareTo(a.at));
    return books;
  }

  Future<List<ComicSavedBook>> list(String source) async {
    final parent = Directory(path.join(root.path, comicDownloadFolder(source)));
    if (!await parent.exists()) return const [];
    final books = <ComicSavedBook>[];
    await for (final entity in parent.list()) {
      if (entity is! Directory) continue;
      final book = await _read(entity);
      if (book != null && book.source == source && book.chapters.isNotEmpty) {
        books.add(book);
      }
    }
    books.sort((a, b) => b.at.compareTo(a.at));
    return books;
  }

  Future<ComicSavedBook?> find(String source, String albumId) {
    return _read(folderOf(source, albumId));
  }

  Future<void> delete(String source, String albumId) async {
    final folder = folderOf(source, albumId);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<ComicSavedBook> merge({
    required String source,
    required String albumId,
    required String title,
    required String author,
    required String coverFile,
    required bool replaceTitle,
    required ComicSavedChapter chapter,
  }) async {
    final folder = folderOf(source, albumId);
    await folder.create(recursive: true);
    final current = await _read(folder);
    final chapters = <ComicSavedChapter>[
      for (final item in current?.chapters ?? const <ComicSavedChapter>[])
        if (item.id != chapter.id) item,
      chapter,
    ]..sort((a, b) => a.sort.compareTo(b.sort));
    final keptTitle = current == null || current.title.isEmpty || replaceTitle
        ? (title.isEmpty ? (current?.title ?? '') : title)
        : current.title;
    final book = ComicSavedBook(
      source: source,
      id: albumId,
      title: keptTitle,
      author: author.isNotEmpty ? author : (current?.author ?? ''),
      coverFile: coverFile.isNotEmpty ? coverFile : (current?.coverFile ?? ''),
      directory: folder.path,
      chapters: chapters,
      at: DateTime.now().millisecondsSinceEpoch,
    );
    await _write(book);
    return book;
  }

  Future<ComicSavedBook?> _read(Directory folder) async {
    final file = File(path.join(folder.path, 'book.json'));
    if (!await file.exists()) return null;
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is! Map) return null;
      final id = data['id']?.toString() ?? '';
      if (id.isEmpty) return null;
      final chapters = <ComicSavedChapter>[];
      for (final item
          in data['chapters'] is List ? data['chapters'] as List : const []) {
        if (item is! Map) continue;
        final chapterId = item['id']?.toString() ?? '';
        if (chapterId.isEmpty) continue;
        final pages = <String>[];
        for (final page
            in item['pages'] is List ? item['pages'] as List : const []) {
          final relative = page.toString();
          if (relative.isEmpty) continue;
          pages.add(path.join(folder.path, path.joinAll(relative.split('/'))));
        }
        if (pages.isEmpty) continue;
        chapters.add(
          ComicSavedChapter(
            id: chapterId,
            title: item['title']?.toString() ?? '',
            sort:
                int.tryParse(item['sort']?.toString() ?? '') ??
                chapters.length + 1,
            files: pages,
          ),
        );
      }
      chapters.sort((a, b) => a.sort.compareTo(b.sort));
      final cover = data['cover']?.toString() ?? '';
      return ComicSavedBook(
        source: data['source']?.toString() ?? '',
        id: id,
        title: data['title']?.toString() ?? '',
        author: data['author']?.toString() ?? '',
        coverFile: cover.isEmpty
            ? ''
            : path.join(folder.path, path.joinAll(cover.split('/'))),
        directory: folder.path,
        chapters: chapters,
        at: int.tryParse(data['at']?.toString() ?? '') ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(ComicSavedBook book) async {
    final folder = Directory(book.directory);
    final payload = {
      'source': book.source,
      'id': book.id,
      'title': book.title,
      'author': book.author,
      'cover': book.coverFile.isEmpty
          ? ''
          : path
                .relative(book.coverFile, from: folder.path)
                .replaceAll(r'\', '/'),
      'at': book.at,
      'chapters': [
        for (final chapter in book.chapters)
          {
            'id': chapter.id,
            'title': chapter.title,
            'sort': chapter.sort,
            'pages': [
              for (final file in chapter.files)
                path.relative(file, from: folder.path).replaceAll(r'\', '/'),
            ],
          },
      ],
    };
    final file = File(path.join(folder.path, 'book.json'));
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
  }
}

Future<ComicDownloadResult> downloadComic({
  required JmClient client,
  required ComicBook book,
  ComicDownloadCancel? cancel,
  void Function(ComicDownloadTick tick)? onTick,
}) async {
  final library = ComicLibrary(client.store.downloads);
  final links = book.chapters.isEmpty
      ? [ComicChapterLink(id: book.id, title: book.title, sort: 1)]
      : book.chapters;
  var saved = 0;
  var failed = 0;
  final stopped = cancel ?? ComicDownloadCancel();
  final coverFile = await _cover(client, library, book, stopped);

  for (var index = 0; index < links.length; index++) {
    if (stopped.requested) break;
    final link = links[index];
    if (comicBlocked([link.title])) continue;
    final title = link.title.isEmpty ? '第${link.sort}话' : link.title;
    onTick?.call(
      ComicDownloadTick(
        chapterTitle: title,
        chapterIndex: index + 1,
        chapterCount: links.length,
        pageDone: 0,
        pageCount: 0,
      ),
    );
    ComicChapter chapter;
    try {
      chapter = await client.chapter(link.id, albumId: book.id);
    } catch (_) {
      failed += 1;
      continue;
    }
    if (stopped.requested) break;
    final folder = library.folderOf(client.source, book.id);
    final chapterDir = Directory(
      path.join(folder.path, comicDownloadFolder(link.id)),
    );
    await chapterDir.create(recursive: true);
    final files = List<String?>.filled(chapter.pages.length, null);
    var done = 0;
    Future<void> one(int page) async {
      if (stopped.requested) return;
      final target = File(
        path.join(
          chapterDir.path,
          '${(page + 1).toString().padLeft(4, '0')}.img',
        ),
      );
      try {
        if (await target.exists() && await target.length() > 32) {
          files[page] = target.path;
        } else {
          final bytes = await client.loadImage(
            chapter.pages[page],
            scrambleId: chapter.scrambleId,
            albumId: int.tryParse(book.id) ?? 0,
          );
          if (stopped.requested) return;
          final part = File('${target.path}.part');
          await part.writeAsBytes(bytes, flush: true);
          if (await target.exists()) await target.delete();
          await part.rename(target.path);
          files[page] = target.path;
        }
      } catch (_) {
        failed += 1;
      }
      done += 1;
      onTick?.call(
        ComicDownloadTick(
          chapterTitle: title,
          chapterIndex: index + 1,
          chapterCount: links.length,
          pageDone: done,
          pageCount: chapter.pages.length,
        ),
      );
    }

    await _pool(3, chapter.pages.length, one);
    final ready = [
      for (final file in files)
        if (file != null) file,
    ];
    saved += ready.length;
    if (ready.isEmpty) continue;
    await library.merge(
      source: client.source,
      albumId: book.id,
      title: book.title,
      author: book.author,
      coverFile: coverFile,
      replaceTitle: links.length > 1,
      chapter: ComicSavedChapter(
        id: link.id,
        title: title,
        sort: link.sort,
        files: ready,
      ),
    );
  }

  return ComicDownloadResult(
    pages: saved,
    failed: failed,
    cancelled: stopped.requested,
  );
}

Future<String> _cover(
  JmClient client,
  ComicLibrary library,
  ComicBook book,
  ComicDownloadCancel cancel,
) async {
  if (book.cover.isEmpty || cancel.requested) return '';
  final folder = library.folderOf(client.source, book.id);
  await folder.create(recursive: true);
  final target = File(path.join(folder.path, 'cover.img'));
  try {
    if (await target.exists() && await target.length() > 32) return target.path;
    final bytes = await client.loadCover(book.cover);
    if (cancel.requested) return '';
    await target.writeAsBytes(bytes, flush: true);
    return target.path;
  } catch (_) {
    return '';
  }
}

Future<void> _pool(
  int limit,
  int count,
  Future<void> Function(int index) job,
) async {
  var next = 0;
  Future<void> worker() async {
    while (true) {
      final index = next;
      next += 1;
      if (index >= count) return;
      await job(index);
    }
  }

  final workers = limit < count ? limit : count;
  if (workers == 0) return;
  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
}
