import 'dart:async';

import 'package:flutter/material.dart';

import '../../comic/blocklist.dart';
import '../../comic/comic_controller.dart';
import '../../comic/comic_download.dart';
import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../app_scope.dart';
import '../shell/app_shell.dart';
import '../widgets/drama_grid.dart';
import '../widgets/focus_ring.dart';
import '../widgets/motion/motion_widgets.dart';
import '../widgets/page_header.dart';
import '../widgets/status_view.dart';
import 'comic_context.dart';
import 'comic_source.dart';
import 'comic_detail_page.dart';
import 'comic_reader_page.dart';
import 'comic_widgets.dart';

/// 「追漫」Tab 落地页：在收藏和已下载之间切换。
class FavoriteComicPage extends StatefulWidget {
  const FavoriteComicPage({
    super.key,
    required this.onBrowse,
    this.active = true,
  });

  final VoidCallback onBrowse;
  final bool active;

  @override
  State<FavoriteComicPage> createState() => _FavoriteComicPageState();
}

class _FavoriteComicPageState extends State<FavoriteComicPage> {
  final _firstPoster = FocusNode();
  final _entered = <Object>{};
  var _shelf = 'favorite';
  var _downloads = <ComicSavedBook>[];
  var _downloadsReady = false;
  var _repairing = false;
  JmClient? _fallback;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    unawaited(
      ComicContext.of(context).ensureStarted(AppScope.of(context).repository),
    );
    if (_shelf == 'download') unawaited(_loadDownloads());
  }

  @override
  void didUpdateWidget(FavoriteComicPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active && _shelf == 'download') {
      unawaited(_loadDownloads());
    }
  }

  @override
  void dispose() {
    _fallback?.close();
    _firstPoster.dispose();
    super.dispose();
  }

  JmClient? _readerClient(ComicController comic, String source) {
    final existing = comic.client;
    if (existing != null && existing.source == source) return existing;
    final store = comic.store;
    if (store == null) return null;
    if (_fallback != null && _fallback!.source == source) return _fallback;
    _fallback?.close();
    _fallback = JmClient(
      store: store,
      repository: AppScope.of(context).repository,
      source: source,
    );
    return _fallback;
  }

  Future<void> _loadDownloads() async {
    final store = ComicContext.of(context).store;
    if (store == null) return;
    final rows = await ComicLibrary(store.downloads).listAll();
    if (!mounted || _shelf != 'download') return;
    final shown = [
      for (final book in rows)
        if (!comicBlocked([book.title, book.author])) book,
    ];
    setState(() {
      _downloadsReady = true;
      _downloads = shown;
    });
    if (!_repairing) unawaited(_repair(shown));
  }

  Future<void> _repair(List<ComicSavedBook> rows) async {
    if (_repairing) return;
    _repairing = true;
    var changed = false;
    try {
      final comic = ComicContext.of(context);
      for (final book in rows) {
        if (!comicSavedNeedsRepair(book)) continue;
        final client = _readerClient(comic, book.source);
        if (client == null) continue;
        if (await repairComicDownload(client: client, saved: book)) {
          changed = true;
        }
      }
    } finally {
      _repairing = false;
    }
    if (changed && mounted && _shelf == 'download') await _loadDownloads();
  }

  Future<void> _openSaved(ComicSavedBook saved) async {
    final comic = ComicContext.of(context);
    if (saved.source != comic.sourceId &&
        comic.sites.any((site) => site.id == saved.source)) {
      await comic.select(saved.source);
    }
    if (!mounted) return;
    final client = _readerClient(ComicContext.of(context), saved.source);
    if (client == null) return;
    await openPage<void>(
      context,
      (_) =>
          ComicDetailPage(client: client, book: saved.toBook(), saved: saved),
    );
    if (!mounted) return;
    await _loadDownloads();
  }

  Future<void> _open(ComicFavorite row) async {
    final comic = ComicContext.of(context);
    if (row.source != comic.sourceId &&
        comic.sites.any((s) => s.id == row.source)) {
      await comic.select(row.source);
    }
    if (!mounted) return;
    final client = comic.client;
    if (client == null) return;
    final progress = comic.progress
        .where((item) => item.albumId == row.id && item.source == row.source)
        .firstOrNull;
    if (progress == null) {
      final book = ComicBook(
        id: row.id,
        title: row.title,
        author: row.author,
        tags: row.tags,
        cover: row.cover,
      );
      await openPage<void>(
        context,
        (_) => ComicDetailPage(client: client, book: book),
      );
    } else {
      await openPage<void>(
        context,
        (_) => ComicReaderPage(
          client: client,
          albumId: row.id,
          chapterId: progress.chapterId,
          title: progress.title,
          initialPage: progress.page,
        ),
      );
    }
    if (!mounted) return;
    await comic.reload();
  }

  Future<void> _unfavorite(ComicFavorite row) async {
    await ComicContext.of(context).setFavorite(row, false);
  }

  @override
  Widget build(BuildContext context) {
    final comic = ComicContext.of(context);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          PageHeader(
            title: '追漫',
            actions: [
              const ComicSourceButton(),
              IconButton(
                tooltip: '刷新',
                onPressed: _shelf == 'download'
                    ? () => unawaited(_loadDownloads())
                    : comic.client == null
                    ? null
                    : () => unawaited(comic.rescan()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final item in const [
                    ('收藏', 'favorite'),
                    ('已下载', 'download'),
                  ])
                    ChoiceChip(
                      label: Text(item.$1),
                      selected: _shelf == item.$2,
                      onSelected: (_) {
                        setState(() => _shelf = item.$2);
                        if (_shelf == 'download') unawaited(_loadDownloads());
                      },
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _shelf == 'download' ? _downloadBody(comic) : _body(comic),
          ),
        ],
      ),
    );
  }

  Widget _body(ComicController comic) {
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
    final client = comic.client;
    if (client == null || comic.status == ComicStatus.loading) {
      return const StatusView.loading(title: '正在连接漫画站');
    }
    final favorites = [
      for (final row in comic.favorites)
        if (!comicBlocked([row.title, row.author, ...row.tags])) row,
    ];
    if (favorites.isEmpty) {
      return StatusView(
        icon: Icons.favorite_border_rounded,
        title: '还没有收藏',
        message: '在漫画封面上点收藏，之后可以在这里继续看。',
        action: '去浏览',
        onAction: widget.onBrowse,
      );
    }
    final progress = {
      for (final row in comic.progress)
        if (!comicBlocked([row.title]))
          '${row.source}\u0000${row.albumId}': row,
    };
    final groups = _groupBySource(comic, favorites);
    return _grid(context, groups, progress, client);
  }

  Widget _downloadBody(ComicController comic) {
    if (!_downloadsReady ||
        (comic.store == null && comic.status == ComicStatus.loading)) {
      return const StatusView.loading(title: '正在读取下载');
    }
    if (_downloads.isEmpty) {
      return const StatusView(
        icon: Icons.download_rounded,
        title: '还没有下载',
        message: '在漫画详情里点下载，之后可以在这里打开。',
      );
    }
    final client = _readerClient(comic, _downloads.first.source);
    if (client == null) {
      return const StatusView.loading(title: '正在读取下载');
    }
    final names = <String, String>{
      for (final site in comic.sites) site.id: site.name,
    };
    final groups = <String, List<ComicSavedBook>>{};
    for (final book in _downloads) {
      groups.putIfAbsent(book.source, () => []).add(book);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final formFactor = AppScope.formFactorOf(context);
        final inset = switch (formFactor) {
          FormFactor.phone => 16.0,
          FormFactor.television => televisionInset,
          FormFactor.pad || FormFactor.window => 24.0,
        };
        final gap = switch (formFactor) {
          FormFactor.phone => 10.0,
          FormFactor.television => 20.0,
          FormFactor.pad => 16.0,
          FormFactor.window => 18.0,
        };
        final runGap = switch (formFactor) {
          FormFactor.phone => 20.0,
          FormFactor.television => 24.0,
          FormFactor.pad => 20.0,
          FormFactor.window => 22.0,
        };
        final width = constraints.maxWidth - inset * 2;
        final columns = _columns(context, width);
        final tile = (width - gap * (columns - 1)) / columns;
        return CustomScrollView(
          slivers: [
            for (final entry in groups.entries) ...[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 16, inset, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    names[entry.key] ?? entry.key,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: runGap,
                    mainAxisExtent: _cardExtent(context, tile),
                  ),
                  itemCount: entry.value.length,
                  itemBuilder: (context, index) {
                    final book = entry.value[index];
                    return _DownloadCard(
                      book: book,
                      client: client,
                      onOpen: () => unawaited(_openSaved(book)),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  List<(String, String, List<ComicFavorite>)> _groupBySource(
    ComicController comic,
    List<ComicFavorite> favorites,
  ) {
    final names = <String, String>{
      for (final site in comic.sites) site.id: site.name,
    };
    final groups = <String, List<ComicFavorite>>{};
    for (final row in favorites) {
      groups.putIfAbsent(row.source, () => []).add(row);
    }
    final result = <(String, String, List<ComicFavorite>)>[];
    for (final entry in groups.entries) {
      final name = names[entry.key] ?? entry.key;
      result.add((entry.key, name, entry.value));
    }
    return result;
  }

  Widget _grid(
    BuildContext context,
    List<(String, String, List<ComicFavorite>)> groups,
    Map<String, ComicProgress> progress,
    JmClient client,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final formFactor = AppScope.formFactorOf(context);
        final inset = switch (formFactor) {
          FormFactor.phone => 16.0,
          FormFactor.television => televisionInset,
          FormFactor.pad || FormFactor.window => 24.0,
        };
        final gap = switch (formFactor) {
          FormFactor.phone => 10.0,
          FormFactor.television => 20.0,
          FormFactor.pad => 16.0,
          FormFactor.window => 18.0,
        };
        final runGap = switch (formFactor) {
          FormFactor.phone => 20.0,
          FormFactor.television => 24.0,
          FormFactor.pad => 20.0,
          FormFactor.window => 22.0,
        };
        final width = constraints.maxWidth - inset * 2;
        final columns = _columns(context, width);
        final tile = (width - gap * (columns - 1)) / columns;
        return CustomScrollView(
          slivers: [
            for (final (source, name, rows) in groups) ...[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 16, inset, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: runGap,
                    mainAxisExtent: _cardExtent(context, tile),
                  ),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    return Focus(
                      key: ValueKey(row.id),
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (_, event) =>
                          wrapGridRow(index, columns, rows.length, event),
                      child: EnterOnce(
                        id: row.id,
                        played: _entered,
                        index: index,
                        child: _FavoriteCard(
                          row: row,
                          client: client,
                          progress: progress['$source\u0000${row.id}'],
                          focusNode: index == 0 ? _firstPoster : null,
                          onOpen: () => unawaited(_open(row)),
                          onUnfavorite: () => unawaited(_unfavorite(row)),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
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

  double _cardExtent(BuildContext context, double tile) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final title = scaler.scale(theme.textTheme.bodyMedium!.fontSize!) * 1.35;
    final small = scaler.scale(theme.textTheme.labelSmall!.fontSize!) * 1.3;
    return tile * 1.5 + 6 + title + small * 2 + 8;
  }
}

class _FavoriteCard extends StatefulWidget {
  const _FavoriteCard({
    required this.row,
    required this.client,
    required this.progress,
    required this.onOpen,
    required this.onUnfavorite,
    this.focusNode,
  });

  final ComicFavorite row;
  final JmClient client;
  final ComicProgress? progress;
  final VoidCallback onOpen;
  final VoidCallback onUnfavorite;
  final FocusNode? focusNode;

  @override
  State<_FavoriteCard> createState() => _FavoriteCardState();
}

class _FavoriteCardState extends State<_FavoriteCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = widget.row;
    final progress = widget.progress;
    final visible = focusVisible(_focused);
    return Semantics(
      label: row.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              focusNode: widget.focusNode,
              borderRadius: BorderRadius.circular(12),
              onFocusChange: (focused) => setState(() => _focused = focused),
              onTap: widget.onOpen,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FocusOutline(
                    visible: visible,
                    radius: 12,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ColoredBox(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: ComicCover(
                          client: widget.client,
                          url: row.cover,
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
                        onTap: widget.onUnfavorite,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.favorite_rounded,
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
          ),
          const SizedBox(height: 6),
          Text(
            row.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          if (row.author.isNotEmpty)
            Text(
              row.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (progress != null)
            Text(
              '续读：${progress.title} · 第 ${progress.page + 1} 页',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class _DownloadCard extends StatelessWidget {
  const _DownloadCard({
    required this.book,
    required this.client,
    required this.onOpen,
  });

  final ComicSavedBook book;
  final JmClient client;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cover = book.coverFile.isEmpty
        ? ''
        : Uri.file(book.coverFile).toString();
    return Semantics(
      label: book.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onOpen,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: ComicCover(
                    key: ValueKey(cover),
                    client: client,
                    url: cover,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          Text(
            comicDownloadCaption(book),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
