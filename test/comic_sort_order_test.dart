import 'dart:async';
import 'dart:io';

import 'package:duanju_app/comic/comic_controller.dart';
import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/core_bridge.dart';
import 'package:duanju_app/resource_settings.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/comic/comic_context.dart';
import 'package:duanju_app/ui/comic/comic_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _SortRepository extends FakeRepository {
  final chosen = <String>[];
  Completer<void>? holdSearch;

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
      chosen.add('$page:$category');
      final gate = holdSearch;
      if (gate != null) await gate.future;
      if (page > 1) return const {'items': <Object>[]};
      final title = switch (category.split('\n').first) {
        'mv' => '人气的书',
        'tf' => '喜欢的书',
        _ => '最新的书',
      };
      return {
        'items': [
          {'id': category, 'title': title, 'author': '', 'tags': <String>[]},
        ],
      };
    }
    return const {};
  }
}

class _MemoryStore extends ComicStore {
  _MemoryStore() : super(Directory.systemTemp);

  @override
  Future<String> selected() async => 'jmcomic';

  @override
  Future<void> saveSelected(String id) async {}

  @override
  Future<List<ComicFavorite>> favorites() async => const [];

  @override
  Future<List<ComicProgress>> progress() async => const [];

  @override
  Future<List<String>> recentSearches() async => const [];

  @override
  Future<List<String>> savedTags() async => const [];
}

Future<void> _openComic(WidgetTester tester, _SortRepository repository) async {
  final comic = ComicController(openStore: () async => _MemoryStore());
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
        repository: repository,
        formFactor: FormFactor.window,
        child: ComicContext(controller: comic, child: child!),
      ),
      home: IndexedStack(
        index: 0,
        children: [
          Navigator(
            onGenerateInitialRoutes: (_, _) => [
              MaterialPageRoute<void>(
                builder: (_) => PrimaryScrollController(
                  controller: scroll,
                  child: const Scaffold(body: ComicPage()),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('点禁漫天堂的人气后，搜索请求改用人气排序', (tester) async {
    final repository = _SortRepository();
    await _openComic(tester, repository);

    expect(find.text('最新的书'), findsOneWidget);
    expect(repository.chosen, isNotEmpty);
    expect(repository.chosen.where((item) => item.startsWith('1:')), ['1:mr']);

    await tester.tap(find.text('人气'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(repository.chosen, contains('1:mv'));
    expect(find.text('人气的书'), findsOneWidget);
    expect(find.text('最新的书'), findsNothing);
  });

  testWidgets('列表还在加载时点人气，随后的搜索也要用人气排序', (tester) async {
    final repository = _SortRepository()..holdSearch = Completer<void>();
    await _openComic(tester, repository);

    expect(find.text('人气'), findsOneWidget);
    await tester.tap(find.text('人气'));
    await tester.pump();

    repository.holdSearch!.complete();
    repository.holdSearch = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(repository.chosen, contains('1:mv'));
    expect(find.text('人气的书'), findsOneWidget);
    expect(find.text('最新的书'), findsNothing);
  });
}
