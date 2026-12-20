import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../core_bridge.dart';
import '../diary_service.dart';
import '../resource_settings.dart';
import 'blocklist.dart';
import 'comic_store.dart';
import 'image_decode.dart';

class ComicBlocked implements Exception {
  const ComicBlocked();
}

class ComicBook {
  const ComicBook({
    required this.id,
    required this.title,
    required this.author,
    required this.tags,
    required this.cover,
    this.chapters = const [],
  });

  final String id;
  final String title;
  final String author;
  final List<String> tags;
  final String cover;
  final List<ComicChapterLink> chapters;

  bool get blocked => comicBlocked([title, author, ...tags]);
}

/// Books from the next page that are not already on screen.
/// An empty result means this page repeated the previous one and scrolling
/// should stop.
List<ComicBook> comicFreshBooks(List<ComicBook> current, List<ComicBook> page) {
  final seen = <String>{for (final book in current) comicBookKey(book)};
  final fresh = <ComicBook>[];
  for (final book in page) {
    final key = comicBookKey(book);
    if (key.isEmpty || !seen.add(key)) continue;
    fresh.add(book);
  }
  return fresh;
}

String comicBookKey(ComicBook book) {
  if (book.id.isNotEmpty) return 'id:${book.id}';
  if (book.title.isEmpty && book.cover.isEmpty) return '';
  return 'title:${book.title}\n${book.cover}';
}

class ComicChapterLink {
  const ComicChapterLink({
    required this.id,
    required this.title,
    required this.sort,
  });

  final String id;
  final String title;
  final int sort;
}

class ComicChapter {
  const ComicChapter({
    required this.id,
    required this.albumId,
    required this.title,
    required this.scrambleId,
    required this.pages,
  });

  final String id;
  final String albumId;
  final String title;
  final int scrambleId;
  final List<String> pages;
}

class ComicProxy {
  const ComicProxy(this.host, this.port);
  final String host;
  final int port;

  static Future<ComicProxy?> resolve(ResourceSettings? settings) async {
    final mode = settings?.proxyMode ?? 'auto';
    if (mode == 'direct') return null;
    if (mode == 'manual') return parse(settings?.proxyUrl ?? '');
    if (!Platform.isWindows) return null;
    return _windows();
  }

  static ComicProxy? parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text.contains('://') ? text : 'http://$text');
    if (uri == null || uri.host.isEmpty) return null;
    final port = uri.hasPort ? uri.port : 80;
    return ComicProxy(uri.host, port);
  }

  static Future<ComicProxy?> _windows() async {
    try {
      final result = await Process.run('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
      ]);
      if (result.exitCode != 0) return null;
      final text = '${result.stdout}';
      final enabled = RegExp(
        r'ProxyEnable\s+REG_DWORD\s+0x([0-9a-fA-F]+)',
      ).firstMatch(text);
      if (enabled == null || int.parse(enabled.group(1)!, radix: 16) == 0) {
        return null;
      }
      final server = RegExp(
        r'ProxyServer\s+REG_SZ\s+(\S+)',
      ).firstMatch(text)?.group(1);
      if (server == null) return null;
      return parse(_preferred(server));
    } catch (_) {
      return null;
    }
  }

  static String _preferred(String server) {
    String? http;
    String? any;
    for (final part in server.split(RegExp(r'[;\s]+'))) {
      if (part.isEmpty) continue;
      final split = part.split('=');
      final protocol = split.length == 2 ? split.first : '';
      final address = split.length == 2 ? split.last : part;
      if (protocol == 'http' || protocol.isEmpty) http ??= address;
      any ??= address;
    }
    return http ?? any ?? '';
  }
}

class JmClient {
  JmClient({
    required this.store,
    required this.repository,
    required this.source,
    ComicProxy? proxy,
  }) : _proxy = proxy {
    _http = _openHttp();
  }

  final ComicStore store;
  final AppRepository repository;
  final String source;
  final ComicProxy? _proxy;
  final List<String> _image = [];
  String _cookie = '';
  String _referer = '';
  String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
  String _requestedWith = '';
  late HttpClient _http;
  Future<void>? _reconnecting;
  var _closed = false;

  HttpClient _openHttp() {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    client.findProxy = (uri) {
      final host = uri.host;
      if (_proxy == null ||
          host == 'localhost' ||
          host == '127.0.0.1' ||
          host == '::1') {
        return 'DIRECT';
      }
      return 'PROXY ${_proxy.host}:${_proxy.port}';
    };
    return client;
  }

  Future<List<ComicBook>> search(
    String query,
    int page, {
    String order = 'mr',
    String group = '',
  }) async {
    if (comicBlocked([query])) throw const ComicBlocked();
    final data = await repository.comicInvoke(
      'search',
      page: page,
      query: query,
      category: group.isEmpty ? order : '$order\n$group',
      source: source,
    );
    _remember(data);
    final redirect = data['redirect']?.toString() ?? '';
    if (redirect.isNotEmpty && redirect != '0') {
      final book = await album(redirect);
      return book.blocked ? const [] : [book];
    }
    return _books(data['items']);
  }

  Future<ComicBook> album(String id) async {
    final data = await repository.comicInvoke(
      'album',
      query: id,
      source: source,
    );
    _remember(data);
    final book = _book(data['book']);
    if (book.blocked) throw const ComicBlocked();
    return book;
  }

  Future<ComicChapter> chapter(String id, {required String albumId}) async {
    final data = await repository.comicInvoke(
      'chapter',
      query: id,
      category: albumId,
      source: source,
    );
    _remember(data);
    final raw = data['chapter'];
    if (raw is! Map) throw const FormatException('章节没有内容');
    final row = Map<String, dynamic>.from(raw);
    final title = row['title']?.toString() ?? '';
    final tags = _texts(row['tags']);
    if (comicBlocked([title, ...tags])) throw const ComicBlocked();
    final scramble = int.tryParse(row['scrambleId']?.toString() ?? '');
    return ComicChapter(
      id: row['id']?.toString() ?? id,
      albumId: row['albumId']?.toString() ?? albumId,
      title: title,
      scrambleId: scramble ?? (source == 'jmcomic' ? 220980 : 0),
      pages: [
        for (final item in row['pages'] as List? ?? const [])
          if (item.toString().isNotEmpty) item.toString(),
      ],
    );
  }

  Future<Uint8List> loadImage(
    String url, {
    required int scrambleId,
    required int albumId,
  }) async {
    final local = await _readLocal(url);
    if (local != null) return local;
    final cached = await _readCache(url);
    if (cached != null) return cached;
    final bytes = await _bytes(
      url,
      comicId: comicImageId(url, albumId: albumId),
    );
    if (scrambleId <= 0) {
      await _writeCache(url, bytes);
      return bytes;
    }
    final image = await descrambleComicInBackground(
      bytes,
      comicSegmentCount(
        scrambleId: scrambleId,
        albumId: albumId,
        fileStem: comicFileStem(url),
      ),
    );
    await _writeCache(url, image);
    return image;
  }

  Future<Uint8List> loadCover(String url) async {
    final local = await _readLocal(url);
    if (local != null) return local;
    final cached = await _readCache(url);
    if (cached != null) return cached;
    final bytes = await _bytes(url, comicId: comicImageId(url));
    await _writeCache(url, bytes);
    return bytes;
  }

  void close() {
    _closed = true;
    _http.close(force: true);
  }

  /// Drop the current HTTP connection without disposing this client.
  @visibleForTesting
  void debugDropConnection() => _http.close(force: true);

  void _remember(Map<String, dynamic> data) {
    final hosts = data['imageHosts'];
    if (hosts is List && hosts.isNotEmpty) {
      _image
        ..clear()
        ..addAll([
          for (final item in hosts)
            if (item.toString().isNotEmpty) item.toString(),
        ]);
    }
    final headers = data['headers'];
    if (headers is! Map) return;
    final row = Map<String, dynamic>.from(headers);
    final cookie = row['cookie']?.toString() ?? '';
    final referer = row['referer']?.toString() ?? '';
    final agent = row['userAgent']?.toString() ?? '';
    final requested = row['requestedWith']?.toString() ?? '';
    if (cookie.isNotEmpty) _cookie = cookie;
    if (referer.isNotEmpty) _referer = referer;
    if (agent.isNotEmpty) _userAgent = agent;
    if (requested.isNotEmpty) _requestedWith = requested;
  }

  List<ComicBook> _books(Object? value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map) _book(Map<String, dynamic>.from(item)),
    ].where((book) => book.id.isNotEmpty && !book.blocked).toList();
  }

  ComicBook _book(Object? value) {
    final data = value is Map
        ? Map<String, dynamic>.from(value)
        : const <String, dynamic>{};
    return ComicBook(
      id: data['id']?.toString() ?? '',
      title: data['title']?.toString() ?? '',
      author: data['author']?.toString() ?? '',
      tags: _texts(data['tags']),
      cover: data['cover']?.toString() ?? '',
      chapters:
          [
                for (final item in data['chapters'] as List? ?? const [])
                  if (item is Map)
                    ComicChapterLink(
                      id: item['id']?.toString() ?? '',
                      title: item['title']?.toString() ?? '',
                      sort: int.tryParse(item['sort']?.toString() ?? '') ?? 0,
                    ),
              ]
              .where(
                (item) => item.id.isNotEmpty && !comicBlocked([item.title]),
              )
              .toList(),
    );
  }

  List<String> _texts(Object? value) {
    if (value is List) {
      return [
        for (final item in value) item.toString().trim(),
      ].where((item) => item.isNotEmpty).toList();
    }
    if (value == null) return const [];
    return value
        .toString()
        .split(RegExp(r'[\s,，]+'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<Uint8List> _bytes(String url, {required String comicId}) async {
    try {
      return await _fetchBytes(url);
    } catch (error) {
      await _logImageFailure(url, comicId, error);
      if (_closed) rethrow;
      await _reconnect();
      return _fetchBytes(url);
    }
  }

  Future<void> _reconnect() {
    final pending = _reconnecting;
    if (pending != null) return pending;
    final run = _replaceHttp();
    _reconnecting = run;
    return run.whenComplete(() {
      if (identical(_reconnecting, run)) _reconnecting = null;
    });
  }

  Future<void> _replaceHttp() async {
    if (_closed) return;
    final previous = _http;
    _http = _openHttp();
    try {
      previous.close();
    } catch (_) {}
  }

  Future<void> _logImageFailure(
    String url,
    String comicId,
    Object error,
  ) async {
    final id = comicId.isNotEmpty ? comicId : comicImageId(url);
    final message = _redact('$error');
    DiaryService.add('[Comic] $source $id 图片失败：$message');
    final file = File(
      '${store.directory.parent.path}${Platform.pathSeparator}logs'
      '${Platform.pathSeparator}app.log',
    );
    try {
      await file.parent.create(recursive: true);
      final line = jsonEncode({
        'time': _logTime(DateTime.now()),
        'level': 'error',
        'event': 'comic_image_failed',
        'source': source,
        'comicId': id,
        'message': message,
      });
      await file.writeAsString('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {}
  }

  Future<Uint8List> _fetchBytes(String url) async {
    Object? last;
    final uri = Uri.parse(url);
    final hosts = [
      uri.host,
      for (final host in _image)
        if (host != uri.host) host,
    ];
    for (final host in hosts) {
      try {
        final target = uri.replace(host: host);
        final request = await _http.getUrl(target);
        request.headers.set(HttpHeaders.acceptHeader, 'image/*,*/*;q=0.8');
        request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
        if (_requestedWith.isNotEmpty) {
          request.headers.set('X-Requested-With', _requestedWith);
        }
        if (_referer.isNotEmpty) {
          request.headers.set(HttpHeaders.refererHeader, _referer);
        }
        if (_cookie.isNotEmpty) {
          request.headers.set(HttpHeaders.cookieHeader, _cookie);
        }
        final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
        if (response.statusCode != 200) {
          await response.drain<void>();
          throw HttpException('HTTP ${response.statusCode}', uri: target);
        }
        final builder = BytesBuilder(copy: false);
        await for (final chunk in response) {
          builder.add(chunk);
        }
        return builder.takeBytes();
      } catch (error) {
        last = error;
      }
    }
    throw last ?? StateError('图片没有响应');
  }

  Future<Uint8List?> _readLocal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'file') return null;
    final file = File.fromUri(uri);
    if (!await file.exists()) throw StateError('图片没有响应');
    return file.readAsBytes();
  }

  Future<Uint8List?> _readCache(String url) async {
    final file = File(_cachePath(url));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<void> _writeCache(String url, Uint8List bytes) async {
    final directory = store.cache;
    await directory.create(recursive: true);
    await File(_cachePath(url)).writeAsBytes(bytes, flush: true);
  }

  String _cachePath(String url) =>
      '${store.cache.path}${Platform.pathSeparator}${md5.convert(utf8.encode(url))}';
}

String comicImageId(String url, {int albumId = 0}) {
  if (albumId > 0) return '$albumId';
  final uri = Uri.tryParse(url);
  if (uri == null) return '';
  final parts = uri.pathSegments;
  final photos = parts.indexOf('photos');
  if (photos >= 0 && photos + 1 < parts.length) return parts[photos + 1];
  final albums = parts.indexOf('albums');
  if (albums >= 0 && albums + 1 < parts.length) {
    return parts[albums + 1].split('_').first;
  }
  return '';
}

String _redact(String text) =>
    text.replaceAll(RegExp(r'\?[^\s"]+'), '?[redacted]');

String _logTime(DateTime time) {
  final offset = time.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final hours = offset.inHours.abs().toString().padLeft(2, '0');
  final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
  return '${time.toIso8601String()}$sign$hours:$minutes';
}
