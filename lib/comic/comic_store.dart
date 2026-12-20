import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../catalog_sort.dart';

class ComicProgress {
  const ComicProgress({
    required this.albumId,
    required this.chapterId,
    required this.page,
    required this.title,
    required this.at,
    this.source = 'jmcomic',
  });

  final String albumId;
  final String chapterId;
  final int page;
  final String title;
  final int at;
  final String source;

  Map<String, Object> toJson() => {
    'albumId': albumId,
    'chapterId': chapterId,
    'page': page,
    'title': title,
    'at': at,
    'source': source,
  };

  static ComicProgress? fromJson(Object? value) {
    if (value is! Map) return null;
    final albumId = value['albumId']?.toString() ?? '';
    final chapterId = value['chapterId']?.toString() ?? '';
    if (albumId.isEmpty || chapterId.isEmpty) return null;
    final source = value['source']?.toString() ?? '';
    return ComicProgress(
      albumId: albumId,
      chapterId: chapterId,
      page: int.tryParse(value['page']?.toString() ?? '') ?? 0,
      title: value['title']?.toString() ?? '',
      at: int.tryParse(value['at']?.toString() ?? '') ?? 0,
      source: source.isEmpty ? 'jmcomic' : source,
    );
  }
}

class ComicFavorite {
  const ComicFavorite({
    required this.id,
    required this.title,
    required this.author,
    required this.cover,
    required this.tags,
    required this.at,
    this.source = 'jmcomic',
  });

  final String id;
  final String title;
  final String author;
  final String cover;
  final List<String> tags;
  final int at;
  final String source;

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'cover': cover,
    'tags': tags,
    'at': at,
    'source': source,
  };

  static ComicFavorite? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final tags = value['tags'];
    final source = value['source']?.toString() ?? '';
    return ComicFavorite(
      id: id,
      title: value['title']?.toString() ?? '',
      author: value['author']?.toString() ?? '',
      cover: value['cover']?.toString() ?? '',
      tags: [
        for (final item in tags is List ? tags : const [])
          if (item.toString().trim().isNotEmpty) item.toString().trim(),
      ],
      at: int.tryParse(value['at']?.toString() ?? '') ?? 0,
      source: source.isEmpty ? 'jmcomic' : source,
    );
  }
}

enum ComicFitMode { fitWidth, fitHeight, original }

class ReaderSettings {
  const ReaderSettings({
    this.fitMode = ComicFitMode.fitWidth,
    this.background = 'black',
    this.brightness = 0,
  });

  final ComicFitMode fitMode;
  final String background;
  final int brightness;

  Map<String, Object> toJson() => {
    'fitMode': fitMode.name,
    'background': background,
    'brightness': brightness,
  };

  static ReaderSettings fromJson(Object? value) {
    if (value is! Map) return const ReaderSettings();
    final mode = value['fitMode']?.toString() ?? '';
    return ReaderSettings(
      fitMode: ComicFitMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ComicFitMode.fitWidth,
      ),
      background: value['background']?.toString() ?? 'black',
      brightness: int.tryParse(value['brightness']?.toString() ?? '') ?? 0,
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
  File get _favorites => File(path.join(directory.path, 'favorites.json'));
  File get _selected => File(path.join(directory.path, 'selected.json'));
  File get _readerSettings =>
      File(path.join(directory.path, 'reader-settings.json'));
  File get _searches => File(path.join(directory.path, 'searches.json'));
  File get _tags => File(path.join(directory.path, 'tags.json'));
  Directory get cache => Directory(path.join(directory.path, 'cache'));
  Directory get downloads => Directory(path.join(directory.path, 'downloads'));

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
      jsonEncode({'api': source.api, 'image': source.image}),
    );
  }

  Future<List<ComicProgress>> progress() async {
    try {
      final data = jsonDecode(await _progress.readAsString());
      if (data is! List) return const [];
      return [for (final item in data) ?ComicProgress.fromJson(item)];
    } catch (_) {
      return const [];
    }
  }

  Future<String> selected() async {
    try {
      final data = jsonDecode(await _selected.readAsString());
      if (data is Map) return data['id']?.toString() ?? '';
    } catch (_) {}
    return '';
  }

  Future<void> saveSelected(String id) async {
    await _selected.writeAsString(jsonEncode({'id': id}));
  }

  Future<void> remember(ComicProgress row) async {
    final rows = await progress();
    final next = [
      row,
      for (final item in rows)
        if (item.albumId != row.albumId || item.source != row.source) item,
    ].take(40).toList();
    await _progress.writeAsString(
      jsonEncode([for (final item in next) item.toJson()]),
    );
  }

  Future<List<ComicFavorite>> favorites() async {
    try {
      final data = jsonDecode(await _favorites.readAsString());
      if (data is! List) return const [];
      return [for (final item in data) ?ComicFavorite.fromJson(item)];
    } catch (_) {
      return const [];
    }
  }

  Future<void> setFavorite(ComicFavorite row, bool on) async {
    final next = [
      if (on) row,
      for (final item in await favorites())
        if (item.id != row.id || item.source != row.source) item,
    ].take(500).toList();
    await _favorites.writeAsString(
      jsonEncode([for (final item in next) item.toJson()]),
    );
  }

  Future<void> forget(String albumId, {String source = 'jmcomic'}) async {
    final next = [
      for (final item in await progress())
        if (item.albumId != albumId || item.source != source) item,
    ];
    await _progress.writeAsString(
      jsonEncode([for (final item in next) item.toJson()]),
    );
  }

  Future<void> clearProgress() async {
    await _progress.writeAsString(jsonEncode([]));
  }

  Future<ReaderSettings> readerSettings() async {
    try {
      final data = jsonDecode(await _readerSettings.readAsString());
      return ReaderSettings.fromJson(data);
    } catch (_) {
      return const ReaderSettings();
    }
  }

  Future<void> saveReaderSettings(ReaderSettings settings) async {
    await _readerSettings.writeAsString(jsonEncode(settings.toJson()));
  }

  Future<List<String>> recentSearches() async {
    try {
      final data = jsonDecode(await _searches.readAsString());
      if (data is! List) return const [];
      return [
        for (final item in data)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ].take(20).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> rememberSearch(String text) async {
    final query = text.trim();
    if (query.isEmpty || query.runes.length > 80) return;
    final next = [
      query,
      for (final entry in await recentSearches())
        if (normalizedSearchText(entry) != normalizedSearchText(query)) entry,
    ].take(20).toList();
    await _searches.writeAsString(jsonEncode(next));
  }

  Future<void> forgetSearch(String query) async {
    final next = [
      for (final entry in await recentSearches())
        if (entry != query) entry,
    ];
    await _searches.writeAsString(jsonEncode(next));
  }

  Future<List<String>> savedTags() async {
    try {
      final data = jsonDecode(await _tags.readAsString());
      if (data is! List) return const [];
      return [
        for (final item in data)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ].take(40).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> addSavedTag(String text) async {
    final tag = text.trim();
    if (tag.isEmpty || tag.runes.length > 80) return;
    final next = [
      tag,
      for (final entry in await savedTags())
        if (normalizedSearchText(entry) != normalizedSearchText(tag)) entry,
    ].take(40).toList();
    await _tags.writeAsString(jsonEncode(next));
  }

  Future<void> forgetSavedTag(String tag) async {
    final next = [
      for (final entry in await savedTags())
        if (entry != tag) entry,
    ];
    await _tags.writeAsString(jsonEncode(next));
  }

  List<String> _hosts(Object? value) => [
    for (final item in value is List ? value : const [])
      if (item.toString().trim().isNotEmpty) item.toString().trim(),
  ];
}
