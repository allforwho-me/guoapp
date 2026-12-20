import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core_bridge.dart';
import '../resource_settings.dart';
import 'comic_download.dart';
import 'comic_store.dart';
import 'jm_client.dart';

/// 漫画模块的加载状态。
enum ComicStatus {
  /// 正在初始化（open / ping / 建 client）。
  loading,

  /// 一个漫画站源都还没安装。
  missing,

  /// 初始化失败（如网络不通）。
  failed,

  /// 已就绪，`client` 可用。
  ready,
}

class ComicSite {
  const ComicSite({required this.id, required this.name});

  final String id;
  final String name;
}

class ComicOrder {
  const ComicOrder(this.id, this.name);

  final String id;
  final String name;
}

class ComicGroup {
  const ComicGroup(this.id, this.name, this.children);

  final String id;
  final String name;
  final List<ComicOrder> children;
}

/// 全应用共享的漫画数据源：单例化 [ComicStore] 与 [JmClient]，
/// 缓存收藏与阅读进度，并通过 [ChangeNotifier] 向所有依赖方广播。
typedef ComicDownloadRunner =
    Future<ComicDownloadResult> Function({
      required JmClient client,
      required ComicBook book,
      ComicDownloadCancel? cancel,
      void Function(ComicDownloadTick tick)? onTick,
    });

class ComicController extends ChangeNotifier {
  ComicController({
    Future<ComicStore> Function()? openStore,
    ComicDownloadRunner? downloadRunner,
  }) : _openStore = openStore ?? ComicStore.open,
       _downloadRunner = downloadRunner ?? downloadComic;

  final Future<ComicStore> Function() _openStore;
  final ComicDownloadRunner _downloadRunner;
  ComicDownloadTask? _download;
  AppRepository? _repository;
  bool _opening = false;
  bool _disposed = false;
  ComicStatus _status = ComicStatus.loading;
  ComicStore? _store;
  JmClient? _client;
  String _sourceId = 'jmcomic';
  List<ComicSite> _sites = const [];
  bool _sitesKnown = false;
  final List<Completer<void>> _siteWaiters = [];
  String? _queuedSource;
  List<ComicOrder> _orders = const [];
  List<ComicGroup> _groups = const [];
  List<ComicFavorite> _favorites = const [];
  List<ComicProgress> _progress = const [];
  List<String> _recentSearches = const [];
  List<String> _savedTags = const [];

  ComicStatus get status => _status;
  JmClient? get client => _client;
  ComicStore? get store => _store;
  String get sourceId => _sourceId;
  String get sourceName {
    for (final site in _sites) {
      if (site.id == _sourceId) return site.name;
    }
    return '漫画';
  }

  List<ComicSite> get sites => _sites;

  List<String> get recentSearches => _recentSearches;

  List<String> get savedTags => _savedTags;

  /// 站源列表已经读过（含「一个都没有」）。设置还在读时，这个值可以先为 true。
  bool get sitesKnown => _sitesKnown;

  /// 等到 [_publishSites] 跑过。列表已经在手上时马上返回。
  Future<void> whenSitesKnown() {
    if (_sitesKnown || _disposed) return Future<void>.value();
    final waiter = Completer<void>();
    _siteWaiters.add(waiter);
    return waiter.future;
  }

  List<ComicOrder> get orders {
    if (_orders.isNotEmpty) return _orders;
    if (_sourceId == 'jmcomic') {
      return const [
        ComicOrder('mr', '最新'),
        ComicOrder('mv', '人气'),
        ComicOrder('tf', '喜欢'),
      ];
    }
    return const [];
  }

  List<ComicGroup> get groups => _groups;

  List<ComicFavorite> get favorites => _favorites;
  List<ComicProgress> get progress => _progress;

  /// The comic download in progress, including one hidden to the background.
  ComicDownloadTask? get download => _download;

  /// Starts [book] downloading. A download that is already running is kept.
  ComicDownloadTask startDownload(JmClient client, ComicBook book) {
    final current = _download;
    if (current != null && current.running) return current;
    if (current != null) dismissDownload();
    final task = ComicDownloadTask(client: client, book: book);
    _download = task;
    _notify();
    unawaited(_finishDownload(task));
    return task;
  }

  /// Brings a background download back into its dialog.
  void showDownload() {
    final task = _download;
    if (task == null || !task.background) return;
    task.background = false;
    task.publish();
    _notify();
  }

  /// Closes the dialog without stopping the download.
  void moveDownloadToBackground() {
    final task = _download;
    if (task == null) return;
    task.background = true;
    task.publish();
    _notify();
  }

  void cancelDownload() {
    final task = _download;
    if (task == null || !task.running || task.cancel.requested) return;
    task.cancel.requested = true;
    task.publish();
    _notify();
  }

  /// Drops a finished download and closes a client that is no longer current.
  void dismissDownload() {
    final task = _download;
    if (task == null || task.running) return;
    _download = null;
    _release(task.client);
    _notify();
  }

  /// 惰性初始化，幂等：首次调用才 open/ping/建 client；
  /// status 已 ready 或正在 opening 时直接返回。
  Future<void> ensureStarted(AppRepository repository) async {
    if (_disposed) return;
    if (_opening || _status == ComicStatus.ready) return;
    _repository = repository;
    _opening = true;
    _status = ComicStatus.loading;
    _notify();
    try {
      await _open(repository);
    } finally {
      _opening = false;
    }
    await _drainQueuedSource();
  }

  /// 模块缺失/网络失败后重新 ping。
  Future<void> retry() async {
    if (_disposed) return;
    final repository = _repository;
    if (repository == null || _opening || _status == ComicStatus.ready) return;
    _opening = true;
    _status = ComicStatus.loading;
    _notify();
    try {
      await _open(repository);
    } finally {
      _opening = false;
    }
    await _drainQueuedSource();
  }

  /// 换成另一个已安装的漫画站源。
  ///
  /// 站源列表还在读时，先记下要换的站源，读完再换。直接 return 会让地球按钮点了没反应。
  Future<void> select(String id) async {
    if (_disposed || id.isEmpty) return;
    final repository = _repository;
    if (repository == null) return;
    if (_opening) {
      _queuedSource = id;
      return;
    }
    if (id == _sourceId && _status == ComicStatus.ready) return;
    _opening = true;
    _sourceId = id;
    _orders = const [];
    _groups = const [];
    _status = ComicStatus.loading;
    _release(_client);
    _client = null;
    _notify();
    try {
      await _store?.saveSelected(id);
      await _connect(repository);
    } finally {
      _opening = false;
    }
    await _drainQueuedSource();
  }

  Future<void> _drainQueuedSource() async {
    final queued = _queuedSource;
    _queuedSource = null;
    if (queued == null || queued == _sourceId || _disposed) return;
    await select(queued);
  }

  /// 重新读取已安装的漫画站源，当前站源保持不变。
  Future<void> rescan() async {
    if (_disposed || _opening) return;
    final repository = _repository;
    if (repository == null) return;
    _opening = true;
    try {
      await _connect(repository);
    } finally {
      _opening = false;
    }
    await _drainQueuedSource();
  }

  /// 重读 favorites() + progress() 并 notifyListeners。
  Future<void> reload() async {
    final store = _store;
    if (_disposed || store == null) return;
    final favorites = await store.favorites();
    final progress = await store.progress();
    if (_disposed) return;
    _favorites = favorites;
    _progress = progress;
    _recentSearches = await store.recentSearches();
    _savedTags = await store.savedTags();
    if (_disposed) return;
    _notify();
  }

  Future<void> rememberSearch(String text) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.rememberSearch(text);
    if (_disposed) return;
    _recentSearches = await store.recentSearches();
    if (_disposed) return;
    _notify();
  }

  Future<void> forgetSearch(String query) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.forgetSearch(query);
    if (_disposed) return;
    _recentSearches = await store.recentSearches();
    if (_disposed) return;
    _notify();
  }

  Future<void> addSavedTag(String text) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.addSavedTag(text);
    if (_disposed) return;
    _savedTags = await store.savedTags();
    if (_disposed) return;
    _notify();
  }

  Future<void> forgetSavedTag(String tag) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.forgetSavedTag(tag);
    if (_disposed) return;
    _savedTags = await store.savedTags();
    if (_disposed) return;
    _notify();
  }

  /// 收藏/取消收藏（内部写 store 后 reload）。
  Future<void> setFavorite(ComicFavorite row, bool on) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.setFavorite(row, on);
    await reload();
  }

  /// 删除单条进度。
  Future<void> forget(String albumId, {String source = 'jmcomic'}) async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.forget(albumId, source: source);
    await reload();
  }

  /// 清空全部进度。
  Future<void> clearProgress() async {
    final store = _store;
    if (_disposed || store == null) return;
    await store.clearProgress();
    await reload();
  }

  Future<void> _open(AppRepository repository) async {
    final store = _store ?? await _openStore();
    if (_disposed) return;
    _store = store;
    final saved = await store.selected();
    if (_disposed) return;
    if (saved.isNotEmpty) _sourceId = saved;
    try {
      await _connect(repository);
    } finally {
      if (!_sitesKnown) _publishSites(const []);
    }
  }

  Future<void> _connect(AppRepository repository) async {
    final store = _store;
    if (store == null) return;
    // 先拿站源列表并立刻广播。设了软件密码时，读资源设置会失败，
    // 不能等那次失败和后面的 ping 结束才让地球按钮刷新。
    var sites = const <ComicSite>[];
    try {
      sites = _sitesOf(await repository.comicInvoke('sources'));
    } on AppFailure {
      sites = const [ComicSite(id: 'jmcomic', name: '禁漫天堂')];
    }
    if (_disposed) return;
    _publishSites(sites);
    if (sites.isEmpty) {
      _release(_client);
      _client = null;
      _orders = const [];
      _status = ComicStatus.missing;
      _notify();
      return;
    }
    if (!sites.any((site) => site.id == _sourceId)) {
      _sourceId = sites.first.id;
      await store.saveSelected(_sourceId);
    }
    if (_disposed) return;
    ResourceSettings settings;
    try {
      settings = await repository.resourceSettings();
    } on AppFailure {
      // 锁定/非管理员环境下读取资源设置会被管理员校验拦截，
      // 这里用默认值兜底，保证漫画站源列表仍能正常枚举与切换。
      settings = const ResourceSettings();
    }
    if (_disposed) return;
    final proxy = await ComicProxy.resolve(settings);
    if (_disposed) return;
    Map<String, dynamic> ping;
    try {
      ping = await repository.comicInvoke('ping', source: _sourceId);
    } on AppFailure catch (error) {
      if (_disposed) return;
      _release(_client);
      _client = null;
      final missing = error.message.contains('还没有安装');
      _status = missing ? ComicStatus.missing : ComicStatus.failed;
      _notify();
      return;
    }
    if (_disposed) return;
    _orders = _ordersOf(ping);
    _groups = _groupsOf(ping);
    _release(_client);
    _client = JmClient(
      store: store,
      repository: repository,
      proxy: proxy,
      source: _sourceId,
    );
    final favorites = await store.favorites();
    final progress = await store.progress();
    final searches = await store.recentSearches();
    final tags = await store.savedTags();
    if (_disposed) return;
    _favorites = favorites;
    _progress = progress;
    _recentSearches = searches;
    _savedTags = tags;
    _status = ComicStatus.ready;
    _notify();
  }

  void _publishSites(List<ComicSite> sites) {
    _sites = sites;
    _sitesKnown = true;
    _notify();
    if (_siteWaiters.isEmpty) return;
    final waiters = List<Completer<void>>.of(_siteWaiters);
    _siteWaiters.clear();
    for (final waiter in waiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }

  List<ComicSite> _sitesOf(Map<String, dynamic> data) {
    final raw = data['items'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map && (item['id']?.toString().isNotEmpty ?? false))
          ComicSite(
            id: item['id'].toString(),
            name: (item['name']?.toString().isNotEmpty ?? false)
                ? item['name'].toString()
                : item['id'].toString(),
          ),
    ];
  }

  List<ComicGroup> _groupsOf(Map<String, dynamic> data) {
    final raw = data['groups'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map && (item['id']?.toString().isNotEmpty ?? false))
          ComicGroup(
            item['id'].toString(),
            (item['name']?.toString().isNotEmpty ?? false)
                ? item['name'].toString()
                : item['id'].toString(),
            _ordersOf({'orders': item['children']}),
          ),
    ];
  }

  List<ComicOrder> _ordersOf(Map<String, dynamic> data) {
    final raw = data['orders'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map && (item['id']?.toString().isNotEmpty ?? false))
          ComicOrder(
            item['id'].toString(),
            (item['name']?.toString().isNotEmpty ?? false)
                ? item['name'].toString()
                : item['id'].toString(),
          ),
    ];
  }

  Future<void> _finishDownload(ComicDownloadTask task) async {
    ComicDownloadResult result;
    try {
      result = await _downloadRunner(
        client: task.client,
        book: task.book,
        cancel: task.cancel,
        onTick: (tick) {
          if (_disposed || !identical(_download, task)) return;
          task.tick = tick;
          try {
            task.publish();
          } catch (_) {}
        },
      );
    } catch (_) {
      result = const ComicDownloadResult(pages: 0, failed: 1, cancelled: false);
    }
    if (_disposed || !identical(_download, task)) {
      if (!_disposed) _release(task.client);
      return;
    }
    task.result = result;
    task.publish();
    _notify();
  }

  /// Closes [client] unless it is still fetching a background download.
  void _release(JmClient? client) {
    if (client == null) return;
    final task = _download;
    if (task != null && task.running && identical(task.client, client)) return;
    client.close();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    final task = _download;
    task?.cancel.requested = true;
    _download = null;
    if (task != null && !identical(task.client, _client)) task.client.close();
    _sitesKnown = true;
    if (_siteWaiters.isNotEmpty) {
      final waiters = List<Completer<void>>.of(_siteWaiters);
      _siteWaiters.clear();
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete();
      }
    }
    _client?.close();
    _client = null;
    _store = null;
    super.dispose();
  }
}
