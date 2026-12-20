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
  final tags = <String>[];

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
  Future<List<String>> savedTags() async => List.of(tags);

  @override
  Future<void> addSavedTag(String text) async {
    final tag = text.trim();
    if (tag.isEmpty) return;
    tags
      ..remove(tag)
      ..insert(0, tag);
  }

  @override
  Future<void> forgetSavedTag(String tag) async {
    tags.remove(tag);
  }
}

List<String> _listed(WidgetTester tester) => [
  for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
    (tile.title as Text).data!,
];

Future<void> _openTags(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('saved-search-tags-button')));
  await tester.pump();
}

Future<void> _addTag(WidgetTester tester, String tag) async {
  await tester.enterText(find.byKey(const Key('saved-search-tag-input')), tag);
  await tester.tap(find.byKey(const Key('saved-search-tag-add')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  test('comic tags stay after the store is reopened', () async {
    final directory = Directory.systemTemp.createTempSync('comic-tags-');
    addTearDown(
      () =>
          directory.delete(recursive: true).catchError((Object _) => directory),
    );
    final store = ComicStore(directory);
    await store.addSavedTag('校园');
    await store.addSavedTag('奇幻');
    await store.addSavedTag('校园');
    expect(await store.savedTags(), ['校园', '奇幻']);
    expect(await ComicStore(directory).savedTags(), ['校园', '奇幻']);
  });

  test('video tags stay after the store is reopened', () async {
    final store = await openStore();
    await store.addSavedTag('古装');
    await store.addSavedTag('都市');
    expect(store.savedTags, ['都市', '古装']);
    final restarted = await restartStore(store);
    expect(restarted.savedTags, ['都市', '古装']);
  });

  testWidgets('comic tag button fills the search box and keeps history', (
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

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '甲');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    await _openTags(tester);
    await _addTag(tester, '校园');
    expect(_listed(tester), ['校园']);
    expect(store.tags, ['校园']);

    await tester.tap(find.text('校园'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '校园',
    );

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(_listed(tester), ['甲']);
  });

  testWidgets('video search box tag fills the field and keeps history', (
    tester,
  ) async {
    final store = await openStore();
    await store.rememberSearch('丙');
    await store.addSavedTag('古装');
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
          body: ListenableBuilder(
            listenable: store,
            builder: (context, _) => SourceBar(
              source: '红果短剧',
              searchController: search,
              recentSearches: store.recentSearches,
              savedTags: store.savedTags,
              onAddTag: store.addSavedTag,
              onForgetTag: store.forgetSavedTag,
              onSwitchSource: (_) {},
              onOpenSearch: () {},
              onSearchSubmitted: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await _openTags(tester);
    expect(_listed(tester), ['古装']);
    await tester.tap(find.text('古装'));
    await tester.pump();
    expect(search.text, '古装');

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(_listed(tester), ['丙']);
  });

  testWidgets('video search page tag fills the field', (tester) async {
    final store = await openStore();
    await store.addSavedTag('悬疑');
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

    await _openTags(tester);
    await tester.tap(find.text('悬疑'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '悬疑',
    );
  });
}
