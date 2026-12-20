import 'dart:io';

import 'package:duanju_app/comic/comic_controller.dart';
import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/core_bridge.dart';
import 'package:duanju_app/models.dart';
import 'package:duanju_app/resource_settings.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/comic/comic_context.dart';
import 'package:duanju_app/ui/comic/comic_page.dart';
import 'package:duanju_app/ui/search/search_page.dart';
import 'package:duanju_app/ui/widgets/source_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _ComicRepository extends FakeRepository {
  @override
  Future<ResourceSettings> resourceSettings() async =>
      const ResourceSettings(proxyMode: 'direct');

  @override
  Future<Map<String, dynamic>> comicInvoke(
    String command, {
    int page = 1,
    String query = '',
    String category = '',
    String source = 'jmcomic',
  }) async {
    if (command == 'sources') {
      return {
        'items': [
          {'id': 'jmcomic', 'name': '禁漫天堂'},
        ],
      };
    }
    if (command == 'ping') return const {'ok': true};
    if (command == 'search') {
      if (page > 1) return const {'items': <Object>[]};
      return {
        'items': [
          {
            'id': query.isEmpty ? 'home' : query,
            'title': query.isEmpty ? '首页的书' : query,
            'author': '',
            'tags': <String>[],
          },
        ],
      };
    }
    return const {};
  }
}

class _MemoryStore extends ComicStore {
  _MemoryStore() : super(Directory.systemTemp);

  final searches = <String>[];

  @override
  Future<String> selected() async => 'jmcomic';

  @override
  Future<void> saveSelected(String id) async {}

  @override
  Future<List<ComicFavorite>> favorites() async => const [];

  @override
  Future<List<ComicProgress>> progress() async => const [];

  @override
  Future<List<String>> recentSearches() async => List.of(searches);

  @override
  Future<void> rememberSearch(String text) async {
    final query = text.trim();
    if (query.isEmpty) return;
    searches
      ..remove(query)
      ..insert(0, query);
  }

  @override
  Future<void> forgetSearch(String query) async {
    searches.remove(query);
  }

  @override
  Future<List<String>> savedTags() async => const [];
}

List<String> _historyTitles(WidgetTester tester) => [
  for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
    (tile.title as Text).data!,
];

Future<void> _searchComic(WidgetTester tester, String query) async {
  await tester.tap(find.byType(TextField));
  await tester.pump();
  await tester.enterText(find.byType(TextField), query);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  test('comic searches stay in order after the store is reopened', () async {
    final directory = Directory.systemTemp.createTempSync('comic-search-');
    addTearDown(
      () =>
          directory.delete(recursive: true).catchError((Object _) => directory),
    );
    final store = ComicStore(directory);
    await store.rememberSearch('甲');
    await store.rememberSearch('乙');
    await store.rememberSearch('甲');
    expect(await store.recentSearches(), ['甲', '乙']);
    expect(await ComicStore(directory).recentSearches(), ['甲', '乙']);
  });

  testWidgets('clicking the comic search box lists earlier searches in order', (
    tester,
  ) async {
    final store = _MemoryStore();
    final comic = ComicController(openStore: () async => store);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    addTearDown(comic.dispose);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: _ComicRepository(),
          formFactor: FormFactor.window,
          child: ComicContext(controller: comic, child: child!),
        ),
        home: PrimaryScrollController(
          controller: scroll,
          child: const Scaffold(body: ComicPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await _searchComic(tester, '甲');
    await _searchComic(tester, '乙');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(find.byType(ListTile), findsNothing);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_historyTitles(tester), ['乙', '甲']);
    expect(store.searches, ['乙', '甲']);
  });

  testWidgets('clicking the video search box lists earlier searches in order', (
    tester,
  ) async {
    final store = await openStore();
    await store.rememberSearch('丙');
    await store.rememberSearch('丁');
    final search = TextEditingController();
    addTearDown(search.dispose);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: FakeRepository(),
          formFactor: FormFactor.window,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: SourceBar(
            source: '红果短剧',
            searchController: search,
            recentSearches: store.recentSearches,
            onSwitchSource: (_) {},
            onOpenSearch: () {},
            onSearchSubmitted: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ListTile), findsNothing);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_historyTitles(tester), ['丁', '丙']);

    final restarted = await restartStore(store);
    expect(restarted.recentSearches, ['丁', '丙']);
  });

  testWidgets('clicking the video search page box lists earlier searches', (
    tester,
  ) async {
    final store = await openStore();
    await store.rememberSearch('春');
    await store.rememberSearch('夏');
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: FakeRepository(),
          formFactor: FormFactor.window,
          child: child ?? const SizedBox.shrink(),
        ),
        home: SearchPage(
          store: store,
          source: SourceSite.byId(hongguoSourceId),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_historyTitles(tester), ['夏', '春']);
  });
}
