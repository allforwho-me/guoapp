import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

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
    required ComicSourceFile source,
    ComicProxy? proxy,
  }) : _api = [...source.api],
       _image = [...source.image] {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    client.findProxy = (uri) {
      final host = uri.host;
      if (proxy == null ||
          host == 'localhost' ||
          host == '127.0.0.1' ||
          host == '::1') {
        return 'DIRECT';
      }
      return 'PROXY ${proxy.host}:${proxy.port}';
    };
    _http = client;
  }

  final ComicStore store;
  final List<String> _api;
  final List<String> _image;
  final Map<String, String> _cookies = {};
  final Map<String, int> _scramble = {};
  late final HttpClient _http;
  var _ready = false;

  static const _version = '2.1.13';
  static const _tokenSecret = '185Hcomic3PAPP7R';
  static const _contentSecret = '18comicAPPContent';
  static const _domainSecret = 'diosfjckwpqpdfjkvnqQjsik';
  static const _domainLists = [
    'https://rup4a04-c01.tos-ap-southeast-1.bytepluses.com/newsvr-2025.txt',
    'https://rup4a04-c02.tos-cn-hongkong.bytepluses.com/newsvr-2025.txt',
    'https://rup4a04-c03.tos-cn-beijing.bytepluses.com.cn/newsvr-2025.txt',
  ];

  String get _imageHost =>
      _image.isEmpty ? ComicSourceFile.fallbackImage.first : _image.first;

  Future<List<ComicBook>> search(
    String query,
    int page, {
    String order = 'mr',
  }) async {
    if (comicBlocked([query])) throw const ComicBlocked();
    await _prepare();
    final data = query.isEmpty
        ? await _apiGet('/categories/filter', {
            'page': '$page',
            'order': '',
            'c': '0',
            'o': order,
          })
        : await _apiGet('/search', {
            'main_tag': '0',
            'search_query': query,
            'page': '$page',
            'o': order,
            't': 'a',
          });
    final redirect = data['redirect_aid']?.toString();
    if (redirect != null && redirect.isNotEmpty && redirect != '0') {
      final book = await album(redirect);
      return book.blocked ? const [] : [book];
    }
    return _books(data['content']);
  }

  Future<ComicBook> album(String id, {bool redirect = true}) async {
    await _prepare();
    final data = await _apiGet('/album', {'id': id});
    final series = data['series_id']?.toString() ?? '';
    if (redirect && series.isNotEmpty && series != '0' && series != id) {
      return album(series, redirect: false);
    }
    final book = _book(data, chapters: _chapters(data['series']));
    if (book.blocked) throw const ComicBlocked();
    return book;
  }

  Future<ComicChapter> chapter(String id, {required String albumId}) async {
    await _prepare();
    final data = await _apiGet('/chapter', {'id': id});
    final tags = _texts(data['tags']);
    final title = data['name']?.toString() ?? '';
    if (comicBlocked([title, ...tags])) throw const ComicBlocked();
    final owner = data['series_id']?.toString();
    final resolvedAlbum = owner != null && owner.isNotEmpty && owner != '0'
        ? owner
        : albumId;
    final files = _fileNames(data['images']);
    return ComicChapter(
      id: id,
      albumId: resolvedAlbum,
      title: title,
      scrambleId: await _scrambleId(id, resolvedAlbum),
      pages: [
        for (final file in files) 'https://$_imageHost/media/photos/$id/$file',
      ],
    );
  }

  Future<Uint8List> loadImage(
    String url, {
    required int scrambleId,
    required int albumId,
  }) async {
    final cached = await _readCache(url);
    if (cached != null) return cached;
    final bytes = await _bytes(url);
    final stem = comicFileStem(url);
    final segments = comicSegmentCount(
      scrambleId: scrambleId,
      albumId: albumId,
      fileStem: stem,
    );
    final image = descrambleComic(bytes, segments);
    await _writeCache(url, image);
    return image;
  }

  Future<Uint8List> loadCover(String url) async {
    final cached = await _readCache(url);
    if (cached != null) return cached;
    final bytes = await _bytes(url);
    await _writeCache(url, bytes);
    return bytes;
  }

  void close() => _http.close(force: true);

  Future<void> _prepare() async {
    if (_ready) return;
    await _refreshDomains();
    try {
      final data = await _apiGet('/setting', const {});
      final host = _hostOf(data['img_host']?.toString() ?? '');
      if (host != null && host.isNotEmpty) {
        _image
          ..remove(host)
          ..insert(0, host);
        await store.saveSource(ComicSourceFile(api: _api, image: _image));
      }
    } catch (_) {}
    _ready = true;
  }

  Future<void> _refreshDomains() async {
    for (final url in _domainLists) {
      try {
        final text = await _text(Uri.parse(url), token: false);
        final data = jsonDecode(_decrypt(text.trimLeft(), '', _domainSecret));
        final servers = data is Map ? data['Server'] : null;
        if (servers is! List || servers.isEmpty) continue;
        final hosts = [
          for (final item in servers) ?_hostOf(item.toString()),
        ];
        if (hosts.isEmpty) continue;
        final preferred = _api.isNotEmpty ? _api.first : null;
        if (preferred != null && hosts.remove(preferred)) {
          hosts.insert(0, preferred);
        }
        _api
          ..clear()
          ..addAll(hosts);
        await store.saveSource(ComicSourceFile(api: _api, image: _image));
        return;
      } catch (_) {}
    }
  }

  Future<Map<String, dynamic>> _apiGet(
    String path,
    Map<String, String> query,
  ) async {
    Object? last;
    Map<String, dynamic>? thin;
    for (final host in List<String>.of(_api)) {
      try {
        final decoded = await _apiGetHost(host, path, query);
        if (!_thin(path, decoded)) {
          await _promote(host);
          return decoded;
        }
        thin ??= decoded;
      } catch (error) {
        last = error;
      }
    }
    if (thin != null) return thin;
    throw last ?? StateError('漫画站没有响应');
  }

  bool _thin(String path, Map<String, dynamic> data) {
    if (path != '/chapter') return false;
    return _fileNames(data['images']).isEmpty;
  }

  List<String> _fileNames(Object? images) {
    final raw = images is List
        ? images.map((item) => item.toString())
        : images is String
        ? images.split(RegExp(r'[\s,]+'))
        : const <String>[];
    return [
      for (final item in raw)
        if (item.trim().isNotEmpty) item.trim(),
    ];
  }

  Future<void> _promote(String host) async {
    if (_api.isEmpty || _api.first == host) return;
    _api
      ..remove(host)
      ..insert(0, host);
    await store.saveSource(ComicSourceFile(api: _api, image: _image));
  }

  Future<Map<String, dynamic>> _apiGetHost(
    String host,
    String path,
    Map<String, String> query,
  ) async {
    final secret = path == '/chapter_view_template'
        ? _contentSecret
        : _tokenSecret;
    final stamp = '${DateTime.now().millisecondsSinceEpoch ~/ 1000}';
    final token = md5.convert(utf8.encode('$stamp$secret')).toString();
    final uri = Uri.https(host, path, query);
    final body = await _text(
      uri,
      headers: {'token': token, 'tokenparam': '$stamp,$_version'},
    );
    if (path == '/chapter_view_template') return {'text': body};
    final raw = jsonDecode(body);
    if (raw is! Map) throw const FormatException('响应不是对象');
    final data = raw['data'];
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(_decrypt(data, stamp, _tokenSecret));
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('响应没有内容');
  }

  Future<int> _scrambleId(String chapterId, String albumId) async {
    final cached = _scramble[albumId] ?? _scramble[chapterId];
    if (cached != null) return cached;
    var value = 220980;
    try {
      final data = await _apiGet('/chapter_view_template', {
        'id': chapterId,
        'mode': 'vertical',
        'page': '0',
        'app_img_shunt': '1',
        'express': 'off',
        'v': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
      });
      final match = RegExp(
        r'scramble_id\s*=\s*(\d+)',
      ).firstMatch(data['text']?.toString() ?? '');
      value = int.tryParse(match?.group(1) ?? '') ?? value;
    } catch (_) {}
    _scramble[chapterId] = value;
    _scramble[albumId] = value;
    return value;
  }

  Future<String> _text(
    Uri uri, {
    Map<String, String> headers = const {},
    bool token = true,
  }) async {
    final request = await _http.getUrl(uri);
    request.headers.set(
      HttpHeaders.userAgentHeader,
      'Mozilla/5.0 (Linux; Android 9; V1938CT Build/PQ3A.190705.11211812; wv) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
      'Chrome/91.0.4472.114 Safari/537.36',
    );
    request.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
    if (token) {
      request.headers.set(
        HttpHeaders.refererHeader,
        'https://${_api.isEmpty ? '18comic.vip' : _api.first}/',
      );
    }
    for (final entry in headers.entries) {
      request.headers.set(entry.key, entry.value);
    }
    if (_cookies.isNotEmpty) {
      request.headers.set(
        HttpHeaders.cookieHeader,
        _cookies.entries.map((entry) => '${entry.key}=${entry.value}').join('; '),
      );
    }
    final response = await request.close().timeout(const Duration(seconds: 20));
    _keepCookies(response);
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    return utf8.decode(builder.takeBytes(), allowMalformed: true);
  }

  Future<Uint8List> _bytes(String url) async {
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
        request.headers.set('X-Requested-With', 'com.JMComic3.app');
        request.headers.set(
          HttpHeaders.refererHeader,
          'https://${_api.isEmpty ? host : _api.first}/',
        );
        if (_cookies.isNotEmpty) {
          request.headers.set(
            HttpHeaders.cookieHeader,
            _cookies.entries
                .map((entry) => '${entry.key}=${entry.value}')
                .join('; '),
          );
        }
        final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
        _keepCookies(response);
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

  void _keepCookies(HttpClientResponse response) {
    for (final cookie in response.cookies) {
      if (cookie.name.isEmpty) continue;
      _cookies[cookie.name] = cookie.value;
    }
  }

  String _decrypt(String data, String stamp, String secret) {
    var text = data;
    while (text.isNotEmpty && text.codeUnitAt(0) > 127) {
      text = text.substring(1);
    }
    final key = enc.Key.fromUtf8(
      md5.convert(utf8.encode('$stamp$secret')).toString(),
    );
    final tool = enc.Encrypter(enc.AES(key, mode: enc.AESMode.ecb));
    return tool.decrypt(enc.Encrypted(base64.decode(text)));
  }

  List<ComicBook> _books(Object? value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item is Map) _book(Map<String, dynamic>.from(item)),
    ].where((book) => book.id.isNotEmpty && !book.blocked).toList();
  }

  ComicBook _book(
    Map<String, dynamic> data, {
    List<ComicChapterLink> chapters = const [],
  }) {
    final id = data['id']?.toString() ?? '';
    return ComicBook(
      id: id,
      title: data['name']?.toString() ?? '',
      author: _texts(data['author']).join(' '),
      tags: [
        ..._texts(data['tags']),
        ..._texts(data['category'] is Map ? data['category']['title'] : null),
        ..._texts(
          data['category_sub'] is Map ? data['category_sub']['title'] : null,
        ),
      ],
      cover: 'https://$_imageHost/media/albums/${id}_3x4.jpg',
      chapters: chapters,
    );
  }

  List<ComicChapterLink> _chapters(Object? value) {
    if (value is! List || value.isEmpty) return const [];
    final links = [
      for (final item in value)
        if (item is Map)
          ComicChapterLink(
            id: item['id']?.toString() ?? '',
            title: _chapterTitle(item),
            sort: int.tryParse(item['sort']?.toString() ?? '') ?? 0,
          ),
    ].where((item) => item.id.isNotEmpty && !comicBlocked([item.title])).toList();
    links.sort((a, b) {
      final order = a.sort.compareTo(b.sort);
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    return links;
  }

  String _chapterTitle(Map item) {
    final name = item['name']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
    final sort = int.tryParse(item['sort']?.toString() ?? '') ?? 0;
    return sort > 0 ? '第$sort话' : '未命名章节';
  }

  List<String> _texts(Object? value) {
    if (value == null) return const [];
    if (value is List) {
      return [for (final item in value) item.toString().trim()].where((item) => item.isNotEmpty).toList();
    }
    return value
        .toString()
        .split(RegExp(r'[\s,，]+'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  String? _hostOf(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    final host = uri?.host ?? '';
    return host.isEmpty ? null : host;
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
