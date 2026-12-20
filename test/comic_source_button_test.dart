import 'dart:async';
import 'dart:io';

import 'package:duanju_app/comic/comic_controller.dart';
import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/core_bridge.dart';
import 'package:duanju_app/resource_settings.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/comic/comic_context.dart';
import 'package:duanju_app/ui/comic/comic_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _GatedComicRepository extends FakeRepository {
  _GatedComicRepository({required this.locked});

  final bool locked;
  final sourcesGate = Completer<void>();
  final settingsGate = Completer<void>();
  var settingsStarted = false;
  var settingsFinished = false;

  @override
  Future<ResourceSettings> resourceSettings() async {
    settingsStarted = true;
    await settingsGate.future;
    settingsFinished = true;
    if (locked) throw AppFailure('仅管理员可修改本机资源设置');
    return const ResourceSettings(proxyMode: 'direct');
  }

  @override
  Future<Map<String, dynamic>> comicInvoke(
    String command, {
    int page = 1,
    String query = '',
    String category = '',
    String source = 'jmcomic',
  }) async {
    if (command == 'sources') {
      await sourcesGate.future;
      return {
        'items': [
          {'id': 'jmcomic', 'name': '禁漫天堂'},
          {'id': 'copymanga', 'name': '拷贝漫画'},
        ],
      };
    }
    if (command == 'ping') {
      return {
        'orders': [
          {'id': 'mr', 'name': '最新'},
        ],
      };
    }
    return const {};
  }
}

class _MemoryStore extends ComicStore {
  _MemoryStore() : super(Directory.systemTemp);

  @override
  Future<String> selected() async => '';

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

void main() {
  testWidgets('设了密码时，设置还在读，地球按钮也能打开站源', (tester) async {
    await _openSourcePanel(tester, locked: true);
  });

  testWidgets('没设密码时，设置还在读，地球按钮也能打开站源', (tester) async {
    await _openSourcePanel(tester, locked: false);
  });
}

Future<void> _openSourcePanel(
  WidgetTester tester, {
  required bool locked,
}) async {
  final comic = ComicController(openStore: () async => _MemoryStore());
  final repository = _GatedComicRepository(locked: locked);
  var disposed = false;
  void close() {
    if (disposed) return;
    disposed = true;
    comic.dispose();
  }

  addTearDown(close);

  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => AppScope(
        repository: repository,
        formFactor: FormFactor.phone,
        child: ComicContext(
          controller: comic,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const Scaffold(body: Center(child: ComicSourceButton())),
    ),
  );

  Finder globeFinder() => find.byWidgetPredicate(
    (widget) => widget is IconButton && widget.tooltip == '切换站源',
  );
  IconButton globe() => tester.widget<IconButton>(globeFinder());

  expect(globe().onPressed, isNotNull);
  expect(comic.sites, isEmpty);

  final started = comic.ensureStarted(repository);
  await tester.pump();
  expect(repository.settingsFinished, isFalse);
  expect(repository.settingsStarted, isFalse);
  expect(globe().onPressed, isNotNull);

  await tester.tap(globeFinder());
  await tester.pump();

  repository.sourcesGate.complete();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  expect(comic.sites.map((site) => site.name), ['禁漫天堂', '拷贝漫画']);
  expect(repository.settingsFinished, isFalse);
  expect(find.text('漫画站源'), findsOneWidget);
  expect(find.text('拷贝漫画'), findsOneWidget);
  expect(globe().onPressed, isNotNull);

  if (locked) {
    // 读设置失败后会去查系统代理。这里先卸下界面再结束控制器，
    // 让这次失败被接住，同时不在测试里卡住注册表查询。
    await tester.pumpWidget(const SizedBox.shrink());
    close();
    repository.settingsGate.complete();
    await started;
    expect(repository.settingsFinished, isTrue);
    return;
  }

  repository.settingsGate.complete();
  await started;
  await tester.pump();
  expect(comic.status, ComicStatus.ready);
  expect(comic.sites.map((site) => site.id), ['jmcomic', 'copymanga']);
}
