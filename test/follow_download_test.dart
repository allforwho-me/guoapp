import 'package:duanju_app/core_bridge.dart';
import 'package:duanju_app/download_collections.dart';
import 'package:duanju_app/download_overview.dart';
import 'package:duanju_app/models.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/detail/detail_page.dart';
import 'package:duanju_app/ui/follow/follow_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

class _DownloadRepository extends FakeRepository {
  final localRequests = <({String drama, int episode})>[];
  var missingLocal = false;

  @override
  Future<PlaybackPlan?> localPlayback(Drama drama, Episode episode) async {
    localRequests.add((drama: drama.id, episode: episode.number));
    if (missingLocal) return null;
    return PlaybackPlan(
      url: 'file:///downloads/${drama.id}/${episode.number}.mp4',
      local: true,
    );
  }
}

void main() {
  test('downloaded dramas resume the watched local episode', () {
    final item = DownloadedDrama(drama('saved', title: '已下载的剧'), [
      downloadJob(drama('saved'), 1),
      downloadJob(drama('saved'), 3),
    ], 0);
    expect(downloadedPlayIndex(item, null), 0);
    expect(downloadedPlayIndex(item, watching(item.drama, episode: 3)), 1);
    expect(downloadedPlayIndex(item, watching(item.drama, episode: 2)), 0);
  });

  test('opening a download asks for the local file', () async {
    final repository = _DownloadRepository();
    final show = drama('saved', title: '已下载的剧');
    final plan = await localDownloadPlan(
      repository,
      show,
      Episode(const {}, 2),
    );
    expect(plan.local, isTrue);
    expect(plan.url, contains('/2.mp4'));
    expect(repository.localRequests, [(drama: show.id, episode: 2)]);

    repository.missingLocal = true;
    await expectLater(
      localDownloadPlan(repository, show, Episode(const {}, 2)),
      throwsA(isA<AppFailure>()),
    );
  });

  testWidgets('追剧 lists downloaded videos and opening plays the local file', (
    tester,
  ) async {
    final store = await openStore();
    final followed = drama('follow', title: '正在追的剧');
    final saved = drama('saved', title: '已下载的剧');
    await store.toggleFavorite(followed);

    final repository = _DownloadRepository()
      ..jobs = [downloadJob(saved, 1, bytes: 2048)];
    final downloads = DownloadOverview(
      repository,
      store,
      interval: const Duration(hours: 1),
    );
    final entry = FocusNode();
    addTearDown(entry.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: repository,
          formFactor: FormFactor.window,
          child: child ?? const SizedBox.shrink(),
        ),
        home: FollowPage(
          store: store,
          downloads: downloads,
          entryFocus: entry,
          onExitUp: () {},
        ),
      ),
    );
    await tester.pump();
    await downloads.refresh();
    await tester.pump();

    expect(find.text('正在追的剧'), findsOneWidget);
    expect(find.text('已下载的剧'), findsNothing);
    expect(find.text('编辑'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('follow-shelf-download')));
    await tester.pump();
    await tester.pump();

    expect(find.text('已下载的剧'), findsOneWidget);
    expect(find.text('正在追的剧'), findsNothing);
    expect(find.text('编辑'), findsNothing);

    await tester.tap(find.text('已下载的剧'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.localRequests, [(drama: saved.id, episode: 1)]);
    expect(find.byType(DetailPage), findsNothing);
    downloads.dispose();
  });
}
