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

class _SwitchRepository extends FakeRepository {
  final holdPing = <String, Completer<void>>{};
  final searches = <String>[];
  final chosen = <String>[];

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
          {'id': 'copymanga', 'name': '拷贝漫画'},
        ],
      };
    }
    if (command == 'ping') {
      final gate = holdPing[source];
      if (gate != null) await gate.future;
      return {
        'orders': [
          {'id': 'mr', 'name': '最新'},
        ],
        if (source == 'jmcomic')
          'groups': [
            {
              'id': 'han',
              'name': '韩漫',
              'children': [
                {'id': 'han/serialized', 'name': '更新中'},
              ],
            },
          ],
      };
    }
    if (command == 'search') {
      if (page > 1) return const {'items': <Object>[]};
      searches.add(source);
      chosen.add(category);
      final title = source == 'jmcomic' ? '禁漫的书' : '拷贝的书';
      return {
        'items': [
          {'id': '$source-1', 'title': title, 'author': '', 'tags': <String>[]},
        ],
      };
    }
    return const {};
  }
}

class _MemoryStore extends ComicStore {
  _MemoryStore() : super(Directory.systemTemp);

  var saved = '';

  @override
  Future<String> selected() async => saved;

  @override
  Future<void> saveSelected(String id) async => saved = id;

  @override
  Future<List<ComicFavorite>> favorites() async => const [];

  @override
  Future<List<ComicProgress>> progress() async => const [];

  @override
  Future<List<String>> recentSearches() async => const [];

  @override
  Future<List<String>> savedTags() async => const [];
}

void main() {
  testWidgets('换了漫画站源后，标题和书架跟着换', (tester) async {
    final repository = _SwitchRepository();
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
    expect(find.text('禁漫天堂'), findsOneWidget);
    expect(find.text('禁漫的书'), findsOneWidget);
    expect(find.text('韩漫'), findsOneWidget);
    expect(find.text('更新中'), findsNothing);

    await tester.tap(find.text('韩漫'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('更新中'), findsOneWidget);
    expect(repository.chosen.last, 'mr\nhan');

    await tester.tap(find.text('更新中'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(repository.chosen.last, 'mr\nhan/serialized');

    repository.holdPing['copymanga'] = Completer<void>();
    final switching = comic.select('copymanga');
    await tester.pump();

    expect(find.text('拷贝漫画'), findsOneWidget);
    expect(find.text('禁漫天堂'), findsNothing);
    expect(find.text('禁漫的书'), findsNothing);

    repository.holdPing['copymanga']!.complete();
    await switching;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('拷贝漫画'), findsOneWidget);
    expect(find.text('拷贝的书'), findsOneWidget);
    expect(repository.searches, ['jmcomic', 'jmcomic', 'jmcomic', 'copymanga']);
    expect(comic.sourceId, 'copymanga');
  });
}
