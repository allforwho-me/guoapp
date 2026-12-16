import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../comic/blocklist.dart';
import '../../comic/comic_controller.dart';
import '../../comic/comic_download.dart';
import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../app_scope.dart';
import '../shell/app_shell.dart';
import '../widgets/page_header.dart';
import '../widgets/search_field.dart';
import '../widgets/status_view.dart';
import 'comic_context.dart';
import 'comic_detail_page.dart';
import 'comic_source.dart';
import 'comic_reader_page.dart';
import 'comic_widgets.dart';

class ComicPage extends StatefulWidget {
  const ComicPage({super.key});

  @override
  State<ComicPage> createState() => _ComicPageState();
}

class _ComicPageState extends State<ComicPage> {
  final _search = TextEditingController();
  final _books = <ComicBook>[];
  var _query = '';
  var _order = 'mr';
  var _groupId = '';
  var _childId = '';
  var _scope = 'title';
  var _shelf = 'browse';
  var _page = 1;
  var _loading = true;
  var _more = false;
  var _filling = false;
  var _generation = 0;
  var _failed = false;
  var _loadedSource = '';
  var _reloading = '';
  var _comicCallback = false;
  ComicController? _comicListen;
  String? _message;
  var _downloads = <ComicSavedBook>[];
  JmClient? _fallback;

  ComicController get _comic => _comicListen ?? ComicContext.of(context);

  List<ComicFavorite> get _favorites => [
    for (final row in _comic.favorites)
      if (row.source == _comic.sourceId &&
          !comicBlocked([row.title, row.author, ...row.tags]))
        row,
  ];

  Set<String> get _favoriteIds => {for (final row in _favorites) row.id};

  List<ComicProgress> get _recent => [
    for (final row in _comic.progress)
      if (row.source == _comic.sourceId && !comicBlocked([row.title])) row,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final comic = ComicContext.of(context);
    if (identical(_comicListen, comic)) return;
    _comicListen?.removeListener(_onComic);
    _comicListen = comic;
    comic.addListener(_onComic);
    // 不能在这次构建里直接 ensureStarted。它会立刻 notify，
    // 父级 ComicContext 这个帧已经建过，通知到不了这个页面。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_comicListen, comic)) return;
      unawaited(_kick(comic));
    });
  }

  Future<void> _kick(ComicController comic) async {
    await comic.ensureStarted(AppScope.of(context).repository);
    if (!mounted || !identical(_comicListen, comic)) return;
    _onComic();
  }

  /// 站源切换只改控制器。这里直接听它，标题和书架才跟着换。
  void _onComic() {
    if (!mounted) return;
    final phase = WidgetsBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_comicCallback) return;
      _comicCallback = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _comicCallback = false;
        if (mounted) _onComic();
      });
      return;
    }
    final comic = _comicListen;
    if (comic == null) return;
    final sourceChanged =
        _loadedSource.isNotEmpty && comic.sourceId != _loadedSource;
    if (sourceChanged) {
      _generation++;
      _reloading = '';
      if (_shelf == 'download') unawaited(_loadDownloads());
    }
    setState(() {
      if (sourceChanged && _shelf == 'browse') {
        _books.clear();
        _groupId = '';
        _childId = '';
        _loading = true;
        _failed = false;
        _message = null;
        _page = 1;
        _more = false;
      }
    });
    unawaited(_reloadIfCurrent(comic));
  }

  Future<void> _reloadIfCurrent(ComicController comic) async {
    if (!mounted || _shelf != 'browse') return;
    if (comic.status != ComicStatus.ready) return;
    final client = comic.client;
    if (client == null || client.source != comic.sourceId) return;
    if (comic.sourceId == _loadedSource && !_failed) return;
    await _reload();
  }

  @override
  void dispose() {
    _comicListen?.removeListener(_onComic);
    _fallback?.close();
    _search.dispose();
    super.dispose();
  }

  JmClient? _readerClient() {
    final existing = _comic.client;
    if (existing != null) return existing;
    final store = _comic.store;
    if (store == null) return null;
    if (_fallback != null && _fallback!.source == _comic.sourceId) {
      return _fallback;
    }
    _fallback?.close();
    _fallback = JmClient(
      store: store,
      repository: AppScope.of(context).repository,
      source: _comic.sourceId,
    );
    return _fallback;
  }

  String get _browse => _childId.isNotEmpty ? _childId : _groupId;

  List<ComicOrder> get _openChildren {
    for (final group in _comic.groups) {
      if (group.id == _groupId) return group.children;
    }
    return const [];
  }

  void _pickGroup(String id) {
    setState(() {
      if (_groupId == id) {
        _groupId = '';
        _childId = '';
      } else {
        _groupId = id;
        _childId = '';
      }
    });
    if (_shelf == 'browse') unawaited(_reload());
  }

  void _pickChild(String id) {
    setState(() => _childId = _childId == id ? '' : id);
    if (_shelf == 'browse') unawaited(_reload());
  }

  Future<void> _refresh() async {
    await _comic.rescan();
    if (!mounted) return;
    await _reload();
  }

  Future<void> _reload() async {
    final comic = _comic;
    final client = comic.client;
    if (client == null || client.source != comic.sourceId) return;
    final source = comic.sourceId;
    if (_reloading == source) return;
    _reloading = source;
    final orders = comic.orders;
    if (orders.isNotEmpty && !orders.any((item) => item.id == _order)) {
      _order = orders.first.id;
    }
    _loadedSource = source;
    final generation = ++_generation;
    _filling = false;
    setState(() {
      _loading = true;
      _failed = false;
      _message = null;
      _page = 1;
      _books.clear();
    });
    try {
      if (comicBlocked([_query])) {
        if (!mounted || generation != _generation) return;
        setState(() {
          _loading = false;
          _message = '这个搜索不能用';
        });
        return;
      }
      final books = await client.search(
        _query,
        1,
        order: _order,
        group: _browse,
      );
      if (!mounted || generation != _generation || _comic.sourceId != source) {
        return;
      }
      final fresh = comicFreshBooks(<ComicBook>[], _ordered(books));
      setState(() {
        _books.addAll(fresh);
        _more = fresh.isNotEmpty;
        _loading = false;
      });
    } on ComicBlocked {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _message = '这个搜索不能用';
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    } finally {
      if (_reloading == source) _reloading = '';
    }
  }

  List<ComicBook> _ordered(List<ComicBook> books) {
    if (_scope != 'tag' || _query.trim().isEmpty) return books;
    final needle = _query.trim().toLowerCase();
    final copy = [...books];
    copy.sort((a, b) => _tagRank(a, needle).compareTo(_tagRank(b, needle)));
    return copy;
  }

  int _tagRank(ComicBook book, String needle) {
    final tags = [for (final tag in book.tags) tag.toLowerCase()];
    if (tags.any((tag) => tag == needle)) return 0;
    if (tags.any((tag) => tag.contains(needle))) return 1;
    return 2;
  }

  void _scheduleMore() {
    if (_filling || _loading || !_more || _shelf != 'browse') return;
    _filling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _filling = false;
        return;
      }
      unawaited(_morePages());
    });
  }

  Future<void> _morePages() async {
    final client = _comic.client;
    final generation = _generation;
    if (client == null || !_more || _loading || _shelf != 'browse') {
      if (generation == _generation) _filling = false;
      return;
    }
    final page = _page + 1;
    setState(() => _loading = true);
    try {
      final books = await client.search(
        _query,
        page,
        order: _order,
        group: _browse,
      );
      if (!mounted || generation != _generation) return;
      final fresh = comicFreshBooks(_books, _ordered(books));
      setState(() {
        _page = page;
        _books.addAll(fresh);
        _more = fresh.isNotEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _loading = false);
    } finally {
      if (generation == _generation) _filling = false;
    }
  }

  void _submit(String value) {
    _query = value.trim();
    _shelf = 'browse';
    unawaited(_reload());
  }

  void _searchTag(String tag) {
    if (comicBlocked([tag])) {
      setState(() {
        _message = '这个搜索不能用';
        _books.clear();
        _loading = false;
      });
      return;
    }
    _scope = 'tag';
    _shelf = 'browse';
    _query = tag;
    _search.text = tag;
    unawaited(_reload());
  }

  Future<void> _toggleFavorite(ComicBook book) async {
    final client = _comic.client;
    if (client == null ||
        book.id.isEmpty ||
        comicBlocked([book.title, book.author, ...book.tags])) {
      return;
    }
    final on = !_favoriteIds.contains(book.id);
    await _comic.setFavorite(
      ComicFavorite(
        id: book.id,
        title: book.title,
        author: book.author,
        cover: book.cover,
        tags: book.tags,
        at: DateTime.now().millisecondsSinceEpoch,
        source: client.source,
      ),
      on,
    );
  }

  Future<void> _openBook(ComicBook book) async {
    final client = _comic.client;
    if (client == null) return;
    final tag = await openPage<String>(
      context,
      (_) => ComicDetailPage(client: client, book: book),
    );
    if (!mounted) return;
    await _comic.reload();
    if (tag != null && tag.isNotEmpty) _searchTag(tag);
  }

  List<String> _tagChoices() {
    final counts = <String, int>{};
    for (final book in _books) {
      for (final tag in book.tags) {
        if (comicBlocked([tag])) continue;
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final names = counts.keys.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    return names.take(24).toList();
  }

  List<ComicFavorite> get _shownFavorites {
    final needle = _query.trim().toLowerCase();
    return [
      for (final row in _favorites)
        if (needle.isEmpty ||
            (_scope == 'tag'
                ? row.tags.any((tag) => tag.toLowerCase().contains(needle))
                : row.title.toLowerCase().contains(needle) ||
                      row.author.toLowerCase().contains(needle) ||
                      row.tags.any(
                        (tag) => tag.toLowerCase().contains(needle),
                      )))
          row,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(
            title: _comic.sourceName,
            actions: [
              const ComicSourceButton(),
              IconButton(
                tooltip: '刷新',
                onPressed: _comic.client == null
                    ? null
                    : () => unawaited(_refresh()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: SearchField(
              controller: _search,
              hint: _scope == 'tag' ? '搜索标签' : '搜索书名或标签',
              onSubmitted: _submit,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in const [('书名', 'title'), ('标签', 'tag')])
                    ChoiceChip(
                      label: Text(item.$1),
                      selected: _scope == item.$2,
                      onSelected: (_) {
                        setState(() => _scope = item.$2);
                        if (_shelf == 'browse') unawaited(_reload());
                      },
                    ),
                  for (final item in const [
                    ('浏览', 'browse'),
                    ('收藏', 'favorite'),
                    ('已下载', 'download'),
                  ])
                    ChoiceChip(
                      label: Text(item.$1),
                      selected: _shelf == item.$2,
                      onSelected: (_) {
                        setState(() => _shelf = item.$2);
                        if (_shelf == 'browse') unawaited(_reload());
                        if (_shelf == 'download') unawaited(_loadDownloads());
                      },
                    ),
                  if (_shelf == 'browse')
                    for (final item in _comic.orders)
                      ChoiceChip(
                        label: Text(item.name),
                        selected: _order == item.id,
                        onSelected: (_) {
                          _order = item.id;
                          unawaited(_reload());
                        },
                      ),
                  if (_shelf == 'browse')
                    for (final group in _comic.groups)
                      ChoiceChip(
                        label: Text(group.name),
                        selected: _groupId == group.id,
                        onSelected: (_) => _pickGroup(group.id),
                      ),
                  if (_shelf == 'browse')
                    for (final child in _openChildren)
                      ChoiceChip(
                        label: Text(child.name),
                        selected: _childId == child.id,
                        onSelected: (_) => _pickChild(child.id),
                      ),
                ],
              ),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final comic = _comic;
    if (_shelf == 'download') {
      final reader = _readerClient();
      if (reader == null) {
        return const StatusView.loading(title: '正在读取下载');
      }
      return _downloadBody(reader);
    }
    final client = comic.client;
    if (comic.status == ComicStatus.missing) {
      return StatusView(
        icon: Icons.download_rounded,
        title: '还没有安装漫画站源',
        message: '到我的 › 模块 › 在线仓库下载后再打开。',
        action: '重新检查',
        onAction: () => unawaited(comic.retry()),
      );
    }
    if (comic.status == ComicStatus.failed) {
      return StatusView(
        icon: Icons.cloud_off_rounded,
        title: '漫画站暂时连不上',
        message: '过一会儿再试。',
        action: '重试',
        onAction: () => unawaited(comic.retry()),
      );
    }
    if (_failed && _books.isEmpty && _shelf == 'browse') {
      return StatusView(
        icon: Icons.cloud_off_rounded,
        title: '漫画站暂时连不上',
        message: '过一会儿再试。',
        action: '重试',
        onAction: () => unawaited(_reload()),
      );
    }
    if (client == null ||
        (_loading &&
            _books.isEmpty &&
            _shelf == 'browse' &&
            _message == null)) {
      return const StatusView.loading(title: '正在连接漫画站');
    }
    if (_message != null && _books.isEmpty && _shelf == 'browse') {
      return StatusView(icon: Icons.block_rounded, title: _message!);
    }
    if (_shelf == 'favorite') return _favoriteBody(client);
    if (_books.isEmpty) {
      return const StatusView(icon: Icons.menu_book_outlined, title: '没有找到漫画');
    }
    final tags = _tagChoices();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columns(context, constraints.maxWidth);
        return CustomScrollView(
          primary: true,
          slivers: [
            if (_recent.isNotEmpty)
              SliverToBoxAdapter(child: _continue(context, client)),
            if (tags.isNotEmpty) SliverToBoxAdapter(child: _tagRow(tags)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.54,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index == _books.length) {
                    _scheduleMore();
                    return const Center(child: CircularProgressIndicator());
                  }
                  final book = _books[index];
                  return _Card(
                    book: book,
                    client: client,
                    saved: _favoriteIds.contains(book.id),
                    onOpen: () => unawaited(_openBook(book)),
                    onFavorite: () => unawaited(_toggleFavorite(book)),
                    onTag: _searchTag,
                  );
                }, childCount: _books.length + (_more ? 1 : 0)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _favoriteBody(JmClient client) {
    final rows = _shownFavorites;
    if (_comic.status != ComicStatus.ready) {
      return const StatusView.loading(title: '正在读取收藏');
    }
    if (rows.isEmpty) {
      return const StatusView(
        icon: Icons.bookmark_border_rounded,
        title: '还没有收藏',
        message: '在漫画封面上点书签，之后可以在这里打开。',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columns(context, constraints.maxWidth);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: 0.54,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            final book = ComicBook(
              id: row.id,
              title: row.title,
              author: row.author,
              tags: row.tags,
              cover: row.cover,
            );
            return _Card(
              book: book,
              client: client,
              saved: true,
              onOpen: () => unawaited(_openBook(book)),
              onFavorite: () => unawaited(_toggleFavorite(book)),
              onTag: _searchTag,
            );
          },
        );
      },
    );
  }

  Future<void> _loadDownloads() async {
    final store = _comic.store;
    if (store == null) return;
    final rows = await ComicLibrary(store.downloads).list(_comic.sourceId);
    if (!mounted || _shelf != 'download') return;
    setState(() {
      _downloads = [
        for (final book in rows)
          if (!comicBlocked([book.title, book.author])) book,
      ];
    });
  }

  Future<void> _openSaved(ComicSavedBook saved) async {
    final client = _readerClient();
    if (client == null) return;
    await openPage<void>(
      context,
      (_) =>
          ComicDetailPage(client: client, book: saved.toBook(), saved: saved),
    );
    if (!mounted) return;
    await _loadDownloads();
  }

  Widget _downloadBody(JmClient client) {
    if (_downloads.isEmpty) {
      return const StatusView(
        icon: Icons.download_rounded,
        title: '还没有下载',
        message: '在漫画详情里点下载，之后可以在这里打开。',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columns(context, constraints.maxWidth);
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: 0.54,
          ),
          itemCount: _downloads.length,
          itemBuilder: (context, index) {
            final saved = _downloads[index];
            return _Card(
              book: saved.toBook(),
              client: client,
              saved: _favoriteIds.contains(saved.id),
              onOpen: () => unawaited(_openSaved(saved)),
              onFavorite: () => unawaited(_toggleFavorite(saved.toBook())),
              onTag: _searchTag,
            );
          },
        );
      },
    );
  }

  int _columns(BuildContext context, double width) {
    return switch (AppScope.formFactorOf(context)) {
      FormFactor.phone => 3,
      FormFactor.pad => 5,
      FormFactor.television => 6,
      FormFactor.window => (width / 180).floor().clamp(3, 8),
    };
  }

  Widget _tagRow(List<String> tags) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        itemCount: tags.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final tag = tags[index];
          return ActionChip(label: Text(tag), onPressed: () => _searchTag(tag));
        },
      ),
    );
  }

  Widget _continue(BuildContext context, JmClient client) {
    final row = _recent.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        leading: const Icon(Icons.menu_book_rounded),
        title: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: const Text('继续阅读'),
        onTap: () => openPage(
          context,
          (_) => ComicReaderPage(
            client: client,
            albumId: row.albumId,
            chapterId: row.chapterId,
            title: row.title,
            initialPage: row.page,
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.book,
    required this.client,
    required this.saved,
    required this.onOpen,
    required this.onFavorite,
    required this.onTag,
  });

  final ComicBook book;
  final JmClient client;
  final bool saved;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final ValueChanged<String> onTag;

  @override
  Widget build(BuildContext context) {
    final tag = book.tags.cast<String?>().firstWhere(
      (item) => item != null && item.isNotEmpty && !comicBlocked([item]),
      orElse: () => null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onOpen,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ColoredBox(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: ComicCover(client: client, url: book.cover),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: Material(
                  color: Colors.black45,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onFavorite,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onOpen,
          child: Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        if (tag != null)
          InkWell(
            onTap: () => onTag(tag),
            child: Text(
              tag,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}
