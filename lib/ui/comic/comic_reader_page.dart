import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../comic/comic_store.dart';
import '../../comic/jm_client.dart';
import '../../comic/reader_paging.dart';
import '../app_scope.dart';
import 'comic_download_dialog.dart';
import '../widgets/focus_ring.dart';
import '../widgets/status_view.dart';

class ComicReaderPage extends StatefulWidget {
  const ComicReaderPage({
    super.key,
    required this.client,
    required this.albumId,
    required this.chapterId,
    required this.title,
    this.chapters = const [],
    this.initialPage = 0,
    this.localLibrary,
  });

  final JmClient client;
  final String albumId;
  final String chapterId;
  final String title;
  final List<ComicChapterLink> chapters;
  final int initialPage;

  /// Chapter id to local page file URIs. When set, those chapters are not fetched.
  final Map<String, List<String>>? localLibrary;

  @override
  State<ComicReaderPage> createState() => _ComicReaderPageState();
}

class _Frame {
  const _Frame({
    required this.url,
    required this.chapterId,
    required this.chapterTitle,
    required this.pageIndex,
    required this.pageCount,
    required this.scrambleId,
    required this.albumId,
  });

  final String url;
  final String chapterId;
  final String chapterTitle;
  final int pageIndex;
  final int pageCount;
  final int scrambleId;
  final int albumId;
}

class _ComicReaderPageState extends State<ComicReaderPage> {
  final _scroll = ScrollController();
  final _keys = FocusNode(debugLabel: 'comic-reader');
  final _label = ValueNotifier<String>('');
  final _heights = <int, double>{};
  final _anchor = ComicPageAnchor();
  final _pageKeys = <GlobalKey>[];
  var _frames = <_Frame>[];
  var _links = <ComicChapterLink>[];
  var _loading = true;
  Object? _error;
  var _chrome = true;
  var _ready = false;
  var _appending = false;
  var _noMore = false;
  var _blockedTail = false;
  late String _tailId = widget.chapterId;
  Timer? _saveTimer;

  var _fitMode = ComicFitMode.fitWidth;
  var _background = Colors.black;
  var _brightness = 0.0;
  var _zoom = 1.0;
  var _isFavorite = false;
  var _centering = false;

  @override
  void initState() {
    super.initState();
    _links = widget.chapters;
    FocusManager.instance.addEarlyKeyEventHandler(_onReaderKey);
    unawaited(_loadInitial());
    unawaited(_loadSettings());
    unawaited(_loadFavorite());
  }

  Future<void> _loadFavorite() async {
    final favorites = await widget.client.store.favorites();
    if (!mounted) return;
    setState(() {
      _isFavorite = favorites.any(
        (row) => row.id == widget.albumId && row.source == widget.client.source,
      );
    });
  }

  Future<void> _loadSettings() async {
    final settings = await widget.client.store.readerSettings();
    if (!mounted) return;
    setState(() {
      _fitMode = settings.fitMode;
      _background = _colorFor(settings.background);
      _brightness = settings.brightness / 100.0;
    });
  }

  Color _colorFor(String name) {
    switch (name) {
      case 'white':
        return Colors.white;
      case 'gray':
        return const Color(0xFF1A1A1A);
      case 'sepia':
        return const Color(0xFFE8DCC8);
      default:
        return Colors.black;
    }
  }

  String _nameFor(Color color) {
    if (color == Colors.white) return 'white';
    if (color == const Color(0xFF1A1A1A)) return 'gray';
    if (color == const Color(0xFFE8DCC8)) return 'sepia';
    return 'black';
  }

  Future<void> _saveSettings() async {
    await widget.client.store.saveReaderSettings(
      ReaderSettings(
        fitMode: _fitMode,
        background: _nameFor(_background),
        brightness: (_brightness * 100).round(),
      ),
    );
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onReaderKey);
    _saveTimer?.cancel();
    _label.dispose();
    _keys.dispose();
    _scroll.dispose();
    super.dispose();
  }

  KeyEventResult _onReaderKey(KeyEvent event) {
    if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    if (focusedTextField() != null) return KeyEventResult.ignored;
    _pageWithSpace();
    return KeyEventResult.handled;
  }

  Future<void> _loadInitial() async {
    final local = widget.localLibrary?[widget.chapterId];
    if (local != null) {
      if (!mounted) return;
      setState(() {
        _frames = _framesOf(
          ComicChapter(
            id: widget.chapterId,
            albumId: widget.albumId,
            title: widget.title,
            scrambleId: 0,
            pages: local,
          ),
          widget.title,
        );
        _pageKeys
          ..clear()
          ..addAll([for (var i = 0; i < _frames.length; i++) GlobalKey()]);
        _loading = false;
        _error = local.isEmpty ? StateError('这一话没有下载内容') : null;
      });
      if (local.isNotEmpty) _scheduleJump();
      return;
    }
    try {
      final chapter = await widget.client.chapter(
        widget.chapterId,
        albumId: widget.albumId,
      );
      if (_links.isEmpty) {
        try {
          final book = await widget.client.album(widget.albumId);
          _links = book.chapters;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _frames = _framesOf(
          chapter,
          widget.title.isEmpty ? chapter.title : widget.title,
        );
        _pageKeys
          ..clear()
          ..addAll([for (var i = 0; i < _frames.length; i++) GlobalKey()]);
        _loading = false;
        _error = null;
      });
      _scheduleJump();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  List<_Frame> _framesOf(ComicChapter chapter, String title) {
    final album =
        int.tryParse(chapter.albumId) ?? int.tryParse(widget.albumId) ?? 0;
    return [
      for (var i = 0; i < chapter.pages.length; i++)
        _Frame(
          url: chapter.pages[i],
          chapterId: chapter.id,
          chapterTitle: title,
          pageIndex: i,
          pageCount: chapter.pages.length,
          scrambleId: chapter.scrambleId,
          albumId: album,
        ),
    ];
  }

  void _scheduleJump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _offsetFor(widget.initialPage);
      final max = _scroll.position.maxScrollExtent;
      if (target > 0) _scroll.jumpTo(target.clamp(0.0, max));
      _ready = true;
      _keys.requestFocus();
      _track(_scroll.offset);
    });
  }

  double _estimate(int index) =>
      (_heights[index] ?? MediaQuery.sizeOf(context).width * 1.3) * _zoom;

  double _offsetFor(int page) {
    var acc = 0.0;
    final last = page.clamp(0, _frames.length);
    for (var i = 0; i < last; i++) {
      acc += _estimate(i);
    }
    return acc;
  }

  int _indexFor(double offset) {
    var acc = 0.0;
    for (var i = 0; i < _frames.length; i++) {
      final height = _estimate(i);
      if (acc + height > offset + 24) return i;
      acc += height;
    }
    return _frames.isEmpty ? 0 : _frames.length - 1;
  }

  void _track(double offset) {
    if (!_ready || _frames.isEmpty) return;
    final index = _indexFor(offset);
    final frame = _frames[index];
    final text = frame.pageCount == 0
        ? ''
        : '${frame.chapterTitle}  ${frame.pageIndex + 1} / ${frame.pageCount}';
    if (_label.value != text) _label.value = text;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(
        widget.client.store.remember(
          ComicProgress(
            albumId: widget.albumId,
            chapterId: frame.chapterId,
            page: frame.pageIndex,
            title: frame.chapterTitle,
            source: widget.client.source,
            at: DateTime.now().millisecondsSinceEpoch,
          ),
        ),
      );
    });
  }

  void _scrollBy(double delta) {
    if (!_scroll.hasClients) return;
    final target = (_scroll.offset + delta).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _syncPageKeys() {
    while (_pageKeys.length < _frames.length) {
      _pageKeys.add(GlobalKey());
    }
  }

  RenderBox? _boxOf(int index) {
    if (index < 0 || index >= _pageKeys.length) return null;
    final box = _pageKeys[index].currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize && box.attached) return box;
    return null;
  }

  int _currentPage() {
    if (!_scroll.hasClients || _frames.isEmpty) return 0;
    final offset = _scroll.offset;
    final viewport = _scroll.position.viewportDimension;
    final center = offset + viewport / 2;
    var closest = -1;
    var closestDist = double.infinity;
    for (var i = 0; i < _frames.length; i++) {
      final box = _boxOf(i);
      if (box == null) continue;
      final top = RenderAbstractViewport.of(
        box,
      ).getOffsetToReveal(box, 0).offset;
      final height = box.size.height;
      if (height <= 0) continue;
      final fraction = height * 0.35;
      final lead = fraction < 48 ? (height < 48 ? height : 48.0) : fraction;
      if (offset + 0.5 >= top && offset <= top + lead) return i;
      final dist = (top + height / 2 - center).abs();
      if (dist < closestDist) {
        closestDist = dist;
        closest = i;
      }
    }
    if (closest >= 0) return closest;
    return comicCurrentPage(
      offset: offset,
      viewport: viewport,
      heights: [for (var i = 0; i < _frames.length; i++) _estimate(i)],
    );
  }

  void _pageWithSpace() {
    if (_centering || !_scroll.hasClients || _frames.isEmpty) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _centering = true;
    if (_chrome) {
      setState(() => _chrome = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          _centering = false;
          return;
        }
        unawaited(_centerNextPage());
      });
      return;
    }
    unawaited(_centerNextPage());
  }

  Future<void> _centerNextPage() async {
    try {
      if (!mounted || !_scroll.hasClients || _frames.isEmpty) return;
      final next = _currentPage() + 1;
      if (next >= _frames.length) {
        if (_noMore) return;
        final before = _frames.length;
        await _appendNext();
        if (!mounted || _frames.length <= before || next >= _frames.length) {
          return;
        }
      } else if (_frames.length - next <= 2) {
        unawaited(_appendNext());
      }
      await _centerPage(next);
    } finally {
      _centering = false;
    }
  }

  Future<void> _centerPage(int index) async {
    if (!mounted ||
        index < 0 ||
        index >= _frames.length ||
        !_scroll.hasClients) {
      return;
    }
    _syncPageKeys();
    final ctx = _pageKeys[index].currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      _track(_scroll.offset);
      return;
    }
    var top = 0.0;
    for (var i = 0; i < index; i++) {
      top += _boxOf(i)?.size.height ?? _estimate(i);
    }
    final height = _boxOf(index)?.size.height ?? _estimate(index);
    final target = comicCenteredOffset(
      pageTop: top,
      pageHeight: height,
      viewport: _scroll.position.viewportDimension,
      maxExtent: _scroll.position.maxScrollExtent,
    );
    await _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    if (!mounted || index >= _pageKeys.length) return;
    final built = _pageKeys[index].currentContext;
    if (built == null || !built.mounted || !_scroll.hasClients) return;
    await Scrollable.ensureVisible(
      built,
      alignment: 0.5,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
    _track(_scroll.offset);
  }

  bool _onScroll(ScrollNotification notice) {
    if (notice.metrics.axis != Axis.vertical) return false;
    if (notice is ScrollUpdateNotification) {
      final delta = notice.scrollDelta ?? 0;
      if (!_centering && delta > 18 && _chrome) {
        setState(() => _chrome = false);
      } else if (!_centering && delta < -18 && !_chrome) {
        setState(() => _chrome = true);
      }
      _track(notice.metrics.pixels);
      if (notice.metrics.maxScrollExtent - notice.metrics.pixels < 1400) {
        unawaited(_appendNext());
      }
    }
    return false;
  }

  Future<void> _appendNext() async {
    if (_appending || _noMore || _links.isEmpty) return;
    final current = _links.indexWhere((item) => item.id == _tailId);
    final next = current + 1;
    if (current < 0 || next >= _links.length) {
      if (mounted) setState(() => _noMore = true);
      return;
    }
    setState(() => _appending = true);
    final link = _links[next];
    final local = widget.localLibrary?[link.id];
    if (widget.localLibrary != null) {
      if (!mounted) return;
      if (local == null || local.isEmpty) {
        setState(() {
          _appending = false;
          _noMore = true;
        });
        return;
      }
      final title = link.title.isEmpty ? widget.title : link.title;
      setState(() {
        _frames.addAll(
          _framesOf(
            ComicChapter(
              id: link.id,
              albumId: widget.albumId,
              title: title,
              scrambleId: 0,
              pages: local,
            ),
            title,
          ),
        );
        _tailId = link.id;
        _appending = false;
        _noMore = next + 1 >= _links.length;
      });
      return;
    }
    try {
      final chapter = await widget.client.chapter(
        link.id,
        albumId: widget.albumId,
      );
      if (!mounted) return;
      final title = link.title.isEmpty ? widget.title : link.title;
      setState(() {
        if (chapter.pages.isNotEmpty) {
          _frames.addAll(_framesOf(chapter, title));
        }
        _tailId = link.id;
        _appending = false;
        _noMore = next + 1 >= _links.length && chapter.pages.isEmpty;
      });
      if (chapter.pages.isEmpty && next + 1 < _links.length) {
        unawaited(_appendNext());
      }
    } on ComicBlocked {
      if (!mounted) return;
      setState(() {
        _appending = false;
        _noMore = true;
        _blockedTail = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _appending = false);
    }
  }

  void _openSibling(int delta) {
    final current = _links.indexWhere((item) => item.id == widget.chapterId);
    final next = current + delta;
    if (current < 0 || next < 0 || next >= _links.length) return;
    final chapter = _links[next];
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ComicReaderPage(
          client: widget.client,
          albumId: widget.albumId,
          chapterId: chapter.id,
          title: chapter.title.isEmpty ? widget.title : chapter.title,
          chapters: _links,
          localLibrary: widget.localLibrary,
        ),
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _background == Colors.white
          ? Colors.white
          : const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => _SettingsSheet(
        fitMode: _fitMode,
        background: _background,
        brightness: _brightness,
        isFavorite: _isFavorite,
        onFitMode: (mode) => setState(() => _fitMode = mode),
        onBackground: (color) => setState(() => _background = color),
        onBrightness: (value) => setState(() => _brightness = value),
        onToggleFavorite: AppScope.followComicAllowedOf(context)
            ? _toggleFavorite
            : null,
      ),
    ).then((_) {
      _saveSettings();
      if (mounted) _keys.requestFocus();
    });
  }

  Future<bool> _toggleFavorite() async {
    final book = await widget.client.album(widget.albumId);
    if (!mounted) return _isFavorite;
    final on = !_isFavorite;
    await widget.client.store.setFavorite(
      ComicFavorite(
        id: book.id,
        title: book.title,
        author: book.author,
        cover: book.cover,
        tags: book.tags,
        at: DateTime.now().millisecondsSinceEpoch,
        source: widget.client.source,
      ),
      on,
    );
    if (!mounted) return _isFavorite;
    setState(() => _isFavorite = on);
    return on;
  }

  Future<void> _downloadChapter() async {
    final link = _links.cast<ComicChapterLink?>().firstWhere(
      (item) => item?.id == widget.chapterId,
      orElse: () => null,
    );
    await showComicDownload(
      context,
      client: widget.client,
      book: ComicBook(
        id: widget.albumId,
        title: widget.title,
        author: '',
        tags: const [],
        cover: '',
        chapters: [
          ComicChapterLink(
            id: widget.chapterId,
            title: link?.title.isNotEmpty == true ? link!.title : widget.title,
            sort: link?.sort ?? 1,
          ),
        ],
      ),
    );
  }

  void _zoomBy(double factor) {
    final next = (_zoom * factor).clamp(0.5, 4.0);
    if (next == _zoom) return;
    setState(() => _zoom = next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: _chrome
          ? AppBar(
              backgroundColor: _background,
              foregroundColor: _background == Colors.white
                  ? Colors.black87
                  : Colors.white,
              title: Text(widget.title, maxLines: 1),
              actions: [
                IconButton(
                  tooltip: '上一话',
                  onPressed: () => _openSibling(-1),
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                IconButton(
                  tooltip: '下一话',
                  onPressed: () => _openSibling(1),
                  icon: const Icon(Icons.skip_next_rounded),
                ),
                if (AppScope.followComicAllowedOf(context))
                  IconButton(
                    tooltip: '下载这一话',
                    onPressed: _loading || widget.localLibrary != null
                        ? null
                        : () => unawaited(_downloadChapter()),
                    icon: const Icon(Icons.download_rounded),
                  ),
                IconButton(
                  tooltip: '阅读设置',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            )
          : null,
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const StatusView.loading();
    if (_error != null) {
      final blocked = _error is ComicBlocked;
      return StatusView(
        icon: blocked ? Icons.block_rounded : Icons.cloud_off_rounded,
        title: blocked ? '这一话不显示' : '这一话没有加载出来',
        action: blocked ? null : '重试',
        onAction: blocked
            ? null
            : () => setState(() {
                _loading = true;
                _error = null;
                unawaited(_loadInitial());
              }),
      );
    }
    if (_frames.isEmpty) {
      return const StatusView(
        icon: Icons.image_not_supported_outlined,
        title: '这一话没有页面',
      );
    }
    return KeyboardControls(
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        onKeyEvent: (node, event) {
          final repeated = event is KeyRepeatEvent;
          if (event is! KeyDownEvent && !repeated) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.space) {
            if (HardwareKeyboard.instance.isControlPressed ||
                HardwareKeyboard.instance.isAltPressed ||
                HardwareKeyboard.instance.isMetaPressed) {
              return KeyEventResult.ignored;
            }
            _pageWithSpace();
            return KeyEventResult.handled;
          }
          if (repeated) return KeyEventResult.ignored;
          final page = MediaQuery.sizeOf(context).height * 0.85;
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            _scrollBy(160);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _scrollBy(-160);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.pageDown) {
            _scrollBy(page);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.pageUp) {
            _scrollBy(-page);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Listener(
          onPointerSignal: (event) {
            if (event is! PointerScrollEvent) return;
            if (!HardwareKeyboard.instance.isControlPressed) return;
            final delta = event.scrollDelta.dy;
            if (delta == 0) return;
            _zoomBy(delta < 0 ? 1.1 : 0.9);
          },
          child: Stack(
            children: [
              Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: ListView.builder(
                    controller: _scroll,
                    physics: ComicPagePhysics(anchor: _anchor),
                    primary: false,
                    padding: EdgeInsets.zero,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(2400),
                    itemCount: _frames.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _frames.length) return _footer();
                      _syncPageKeys();
                      final frame = _frames[index];
                      return ComicPageSlot(
                        key: _pageKeys[index],
                        anchor: _anchor,
                        child: _StripImage(
                          client: widget.client,
                          frame: frame,
                          fitMode: _fitMode,
                          background: _background,
                          zoom: _zoom,
                          showDivider: frame.pageIndex == 0 && index > 0,
                          onTap: _openSettings,
                          onHeight: (height) => _heights[index] = height,
                        ),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: ValueListenableBuilder<String>(
                  valueListenable: _label,
                  builder: (context, text, _) {
                    if (text.isEmpty) return const SizedBox.shrink();
                    return IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            text,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_brightness != 0.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: _brightness > 0
                          ? Colors.white.withValues(alpha: _brightness)
                          : Colors.black.withValues(alpha: -_brightness),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer() {
    final text = _blockedTail
        ? '后面的章节不显示'
        : _noMore
        ? '已经是最后一话'
        : '继续下滑，下一话会接在后面';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: _appending
            ? const CircularProgressIndicator()
            : Text(
                text,
                style: TextStyle(
                  color: _background == Colors.white
                      ? Colors.black54
                      : Colors.white70,
                ),
              ),
      ),
    );
  }
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.fitMode,
    required this.background,
    required this.brightness,
    required this.isFavorite,
    required this.onFitMode,
    required this.onBackground,
    required this.onBrightness,
    required this.onToggleFavorite,
  });

  final ComicFitMode fitMode;
  final Color background;
  final double brightness;
  final bool isFavorite;
  final ValueChanged<ComicFitMode> onFitMode;
  final ValueChanged<Color> onBackground;
  final ValueChanged<double> onBrightness;
  final Future<bool> Function()? onToggleFavorite;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late ComicFitMode _fitMode = widget.fitMode;
  late Color _background = widget.background;
  late double _brightness = widget.brightness;
  late bool _isFavorite = widget.isFavorite;
  var _toggling = false;

  bool get _onDark => _background != Colors.white;

  Color get _textColor => _onDark ? Colors.white : Colors.black87;
  Color get _subColor => _onDark ? Colors.white70 : Colors.black54;

  String _nameFor(Color color) {
    if (color == Colors.white) return 'white';
    if (color == const Color(0xFF1A1A1A)) return 'gray';
    if (color == const Color(0xFFE8DCC8)) return 'sepia';
    return 'black';
  }

  Future<void> _toggleFavorite() async {
    final toggle = widget.onToggleFavorite;
    if (_toggling || toggle == null) return;
    setState(() => _toggling = true);
    try {
      final on = await toggle();
      if (mounted) setState(() => _isFavorite = on);
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '阅读设置',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (widget.onToggleFavorite != null)
                  TextButton.icon(
                    onPressed: _toggling ? null : _toggleFavorite,
                    icon: Icon(
                      _isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 20,
                      color: _isFavorite ? Colors.redAccent : _textColor,
                    ),
                    label: Text(
                      _isFavorite ? '已收藏' : '收藏',
                      style: TextStyle(
                        color: _isFavorite ? Colors.redAccent : _textColor,
                        fontSize: 14,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            Text('适配模式', style: TextStyle(color: _subColor, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                _fitButton(ComicFitMode.fitWidth, '适应宽度'),
                const SizedBox(width: 8),
                _fitButton(ComicFitMode.fitHeight, '适应高度'),
                const SizedBox(width: 8),
                _fitButton(ComicFitMode.original, '原始尺寸'),
              ],
            ),
            const SizedBox(height: 20),

            Text('背景色', style: TextStyle(color: _subColor, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                _bgButton('黑色', Colors.black),
                const SizedBox(width: 8),
                _bgButton('灰色', const Color(0xFF1A1A1A)),
                const SizedBox(width: 8),
                _bgButton('白色', Colors.white),
                const SizedBox(width: 8),
                _bgButton('暖黄', const Color(0xFFE8DCC8)),
              ],
            ),
            const SizedBox(height: 20),

            Text('亮度', style: TextStyle(color: _subColor, fontSize: 13)),
            Slider(
              value: _brightness,
              min: -0.6,
              max: 0.3,
              divisions: 18,
              activeColor: Theme.of(context).colorScheme.primary,
              onChanged: (value) {
                setState(() => _brightness = value);
                widget.onBrightness(value);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _fitButton(ComicFitMode mode, String label) {
    final selected = _fitMode == mode;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          setState(() => _fitMode = mode);
          widget.onFitMode(mode);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.2)
                : Colors.transparent,
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : (_textColor.withValues(alpha: 0.3)),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : _textColor,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bgButton(String label, Color color) {
    final selected = _nameFor(_background) == _nameFor(color);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          setState(() => _background = color);
          widget.onBackground(color);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : (_textColor.withValues(alpha: 0.3)),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: _textColor.withValues(alpha: 0.3)),
                ),
              ),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(color: _textColor, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StripImage extends StatefulWidget {
  const _StripImage({
    super.key,
    required this.client,
    required this.frame,
    required this.fitMode,
    required this.background,
    required this.zoom,
    required this.showDivider,
    required this.onTap,
    required this.onHeight,
  });

  final JmClient client;
  final _Frame frame;
  final ComicFitMode fitMode;
  final Color background;
  final double zoom;
  final bool showDivider;
  final VoidCallback onTap;
  final ValueChanged<double> onHeight;

  @override
  State<_StripImage> createState() => _StripImageState();
}

class _StripImageState extends State<_StripImage> {
  Uint8List? _bytes;
  var _aspect = 1.3;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.client.loadImage(
        widget.frame.url,
        scrambleId: widget.frame.scrambleId,
        albumId: widget.frame.albumId,
      );
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();
      if (!mounted) return;
      final aspect = width == 0 ? 1.3 : height / width;
      setState(() {
        _bytes = bytes;
        _aspect = aspect;
      });
      final viewWidth = MediaQuery.sizeOf(context).width;
      final viewHeight = MediaQuery.sizeOf(context).height;
      final divider = widget.showDivider ? 46.0 : 0.0;
      final contentHeight = switch (widget.fitMode) {
        ComicFitMode.fitWidth => viewWidth * aspect * widget.zoom,
        ComicFitMode.fitHeight => viewHeight * widget.zoom,
        ComicFitMode.original => viewHeight * widget.zoom,
      };
      widget.onHeight(contentHeight + divider);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final zoom = widget.zoom;
    final Widget image;
    if (_bytes == null) {
      image = SizedBox(
        width: width,
        height: width * 1.3,
        child: Center(
          child: _failed
              ? const Icon(Icons.broken_image_outlined, color: Colors.white54)
              : const CircularProgressIndicator(),
        ),
      );
    } else {
      switch (widget.fitMode) {
        case ComicFitMode.fitWidth:
          final imageWidth = width * zoom;
          final imageHeight = width * _aspect * zoom;
          image = InteractiveViewer(
            minScale: 1.0,
            maxScale: 1.0,
            panEnabled: zoom > 1.0,
            scaleEnabled: false,
            constrained: false,
            child: SizedBox(
              width: imageWidth,
              height: imageHeight,
              child: Image.memory(
                _bytes!,
                fit: BoxFit.fill,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
          );
        case ComicFitMode.fitHeight:
        case ComicFitMode.original:
          image = SizedBox(
            width: width,
            height: height * zoom,
            child: Center(
              child: Image.memory(
                _bytes!,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
          );
      }
    }
    return GestureDetector(
      onTap: widget.onTap,
      child: ColoredBox(
        color: widget.background,
        child: Column(
          children: [
            if (widget.showDivider)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                child: Text(
                  widget.frame.chapterTitle,
                  style: TextStyle(
                    color: widget.background == Colors.white
                        ? Colors.black54
                        : Colors.white70,
                  ),
                ),
              ),
            image,
          ],
        ),
      ),
    );
  }
}
