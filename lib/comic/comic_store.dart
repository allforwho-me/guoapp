import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class ComicProgress {
  const ComicProgress({
    required this.albumId,
    required this.chapterId,
    required this.page,
    required this.title,
    required this.at,
  });

  final String albumId;
  final String chapterId;
  final int page;
  final String title;
  final int at;

  Map<String, Object> toJson() => {
    'albumId': albumId,
    'chapterId': chapterId,
    'page': page,
    'title': title,
    'at': at,
  };

  static ComicProgress? fromJson(Object? value) {
    if (value is! Map) return null;
    final albumId = value['albumId']?.toString() ?? '';
    final chapterId = value['chapterId']?.toString() ?? '';
    if (albumId.isEmpty || chapterId.isEmpty) return null;
    return ComicProgress(
      albumId: albumId,
      chapterId: chapterId,
      page: int.tryParse(value['page']?.toString() ?? '') ?? 0,
      title: value['title']?.toString() ?? '',
      at: int.tryParse(value['at']?.toString() ?? '') ?? 0,
    );
  }
}

class ComicSourceFile {
  const ComicSourceFile({required this.api, required this.image});

  final List<String> api;
  final List<String> image;

  static const fallbackApi = [
    'www.cdnhjk.net',
    'www.cdngwc.cc',
    'www.cdngwc.net',
    'www.cdngwc.club',
  ];

  static const fallbackImage = [
    'cdn-msp.jmapiproxy1.cc',
    'cdn-msp.jmapiproxy2.cc',
    'cdn-msp2.jmapiproxy2.cc',
    'cdn-msp3.jmapiproxy2.cc',
    'cdn-msp.jmapinodeudzn.net',
    'cdn-msp3.jmapinodeudzn.net',
  ];
}

class ComicStore {
  ComicStore(this.directory);

  final Directory directory;

  static Future<ComicStore> open() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(path.join(support.path, 'comic'));
    await directory.create(recursive: true);
    return ComicStore(directory);
  }

  File get _source => File(path.join(directory.path, 'source.json'));
  File get _progress => File(path.join(directory.path, 'progress.json'));
  Directory get cache => Directory(path.join(directory.path, 'cache'));

  Future<ComicSourceFile> source() async {
    try {
      final data = jsonDecode(await _source.readAsString()) as Map;
      final api = _hosts(data['api']);
      final image = _hosts(data['image']);
      if (api.isNotEmpty && image.isNotEmpty) {
        return ComicSourceFile(api: api, image: image);
      }
    } catch (_) {}
    const fresh = ComicSourceFile(
      api: ComicSourceFile.fallbackApi,
      image: ComicSourceFile.fallbackImage,
    );
    await saveSource(fresh);
    return fresh;
  }

  Future<void> saveSource(ComicSourceFile source) async {
    await _source.writeAsString(
      jsonEncode({
        'api': source.api,
        'image': source.image,
      }),
    );
  }

  Future<List<ComicProgress>> progress() async {
    try {
      final data = jsonDecode(await _progress.readAsString());
      if (data is! List) return const [];
      return [
        for (final item in data) ?ComicProgress.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> remember(ComicProgress row) async {
    final rows = await progress();
    final next = [
      row,
      for (final item in rows)
        if (item.albumId != row.albumId) item,
    ].take(20).toList();
    await _progress.writeAsString(
      jsonEncode([for (final item in next) item.toJson()]),
    );
  }

  Future<void> forget(String albumId) async {
    final next = [
      for (final item in await progress())
        if (item.albumId != albumId) item,
    ];
    await _progress.writeAsString(
      jsonEncode([for (final item in next) item.toJson()]),
    );
  }

  List<String> _hosts(Object? value) => [
    for (final item in value is List ? value : const [])
      if (item.toString().trim().isNotEmpty) item.toString().trim(),
  ];
}
