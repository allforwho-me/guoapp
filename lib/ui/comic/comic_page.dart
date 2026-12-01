import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core_bridge.dart';
import '../../comic/blocklist.dart';
import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../app_scope.dart';
import '../shell/app_shell.dart';
import '../widgets/page_header.dart';
import '../widgets/search_field.dart';
import '../widgets/status_view.dart';
import 'comic_detail_page.dart';
import 'comic_reader_page.dart';

class ComicPage extends StatefulWidget {
  const ComicPage({super.key});

  @override
  State<ComicPage> createState() => _ComicPageState();
}

class _ComicPageState extends State<ComicPage> {
  JmClient? _client;
  final _books = <ComicBook>[];
  var _query = '';
  var _order = 'mr';
  var _page = 1;
  var _loading = true;
  var _more = false;
  var _failed = false;
  var _missing = false;
  String? _message;
  List<ComicProgress> _recent = const [];
  var _opening = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opening || _client != null) return;
    _opening = true;
    final repository = AppScope.of(context).repository;
    unawaited(_start(repository));
  }

  Future<void> _start(AppRepository repository) async {
    final store = await ComicStore.open();
    final settings = await repository.resourceSettings();
    final proxy = await ComicProxy.resolve(settings);
    if (!mounted) return;
    try {
      await repository.comicInvoke('ping');
    } on AppFailure catch (error) {
      if (!mounted) return;
      final missing = error.message.contains('还没有安装');
      setState(() {
        _missing = missing;
        _failed = !missing;
        _loading = false;
      });
      return;
    }
    if (!mounted) return;
    final client = JmClient(store: store, repository: repository, proxy: proxy);
    setState(() {
      _client = client;
      _missing = false;
    });
    await _reload();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _reload() async {
    final client = _client;
    if (client == null) return;
    setState(() {
      _loading = true;
      _failed = false;
      _message = null;
      _page = 1;
      _books.clear();
    });
    try {
      final recent = await client.store.progress();
      final books = await client.search(_query, 1, order: _order);
      if (!mounted) return;
      setState(() {
        _recent = [
          for (final row in recent)
            if (!comicBlocked([row.title])) row,
        ];
        _books.addAll(books);
        _more = books.isNotEmpty;
        _loading = false;
      });
    } on ComicBlocked {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = '这个搜索不能用';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _morePages() async {
    final client = _client;
    if (client == null || !_more || _loading) return;
    final page = _page + 1;
    setState(() => _loading = true);
    try {
      final books = await client.search(_query, page, order: _order);
      if (!mounted) return;
      setState(() {
        _page = page;
        _books.addAll(books);
        _more = books.isNotEmpty;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(
            title: '漫画',
            actions: [
              IconButton(
                tooltip: '刷新',
                onPressed: _client == null ? null : _reload,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: SearchField(
              hint: '搜索漫画',
              onSubmitted: (value) {
                _query = value.trim();
                unawaited(_reload());
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final item in const [
                    ('最新', 'mr'),
                    ('人气', 'mv'),
                    ('喜欢', 'tf'),
                  ])
                    ChoiceChip(
                      label: Text(item.$1),
                      selected: _order == item.$2,
                      onSelected: (_) {
                        _order = item.$2;
                        unawaited(_reload());
                      },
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
    final client = _client;
    if (_missing) {
      return StatusView(
        icon: Icons.download_rounded,
        title: '还没有安装禁漫天堂',
        message: '到我的 › 模块 › 在线仓库下载后再打开。',
        action: '重新检查',
        onAction: () {
          setState(() {
            _missing = false;
            _failed = false;
            _loading = true;
            _opening = true;
          });
          unawaited(_start(AppScope.of(context).repository));
        },
      );
    }
    if (_failed && _books.isEmpty) {
      return StatusView(
        icon: Icons.cloud_off_rounded,
        title: '漫画站暂时连不上',
        message: '过一会儿再试。',
        action: '重试',
        onAction: () {
          if (client == null) {
            setState(() {
              _failed = false;
              _loading = true;
              _opening = true;
            });
            unawaited(_start(AppScope.of(context).repository));
            return;
          }
          unawaited(_reload());
        },
      );
    }
    if (client == null || (_loading && _books.isEmpty && _message == null)) {
      return const StatusView.loading(title: '正在连接漫画站');
    }
    if (_message != null && _books.isEmpty) {
      return StatusView(icon: Icons.block_rounded, title: _message!);
    }
    if (_books.isEmpty) {
      return const StatusView(
        icon: Icons.menu_book_outlined,
        title: '没有找到漫画',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = switch (AppScope.formFactorOf(context)) {
          FormFactor.phone => 3,
          FormFactor.pad => 5,
          FormFactor.television => 6,
          FormFactor.window =>
            (constraints.maxWidth / 180).floor().clamp(3, 8),
        };
        return CustomScrollView(
          primary: true,
          slivers: [
            if (_recent.isNotEmpty)
              SliverToBoxAdapter(child: _continue(context, client)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.62,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index == _books.length) {
                    if (_more && !_loading) unawaited(_morePages());
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _Card(book: _books[index], client: client);
                }, childCount: _books.length + (_more ? 1 : 0)),
              ),
            ),
          ],
        );
      },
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
  const _Card({required this.book, required this.client});
  final ComicBook book;
  final JmClient client;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openPage(
        context,
        (_) => ComicDetailPage(client: client, book: book),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: _Cover(client: client, url: book.cover),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatefulWidget {
  const _Cover({required this.client, required this.url});
  final JmClient client;
  final String url;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  late final Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() async {
    try {
      return await widget.client.loadCover(widget.url);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(child: Icon(Icons.menu_book_outlined));
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
        );
      },
    );
  }
}
