import 'dart:convert';

import 'package:duanju_app/core_bridge.dart';
import 'package:duanju_app/local_profiles.dart';
import 'package:duanju_app/ui/app_scope.dart';
import 'package:duanju_app/ui/users/user_editor.dart';
import 'package:duanju_app/ui/users/users_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('旧用户没有漫画字段时仍可看漫画和追漫', () async {
    final store = await openStore({
      'profiles': jsonEncode([
        LocalProfile(
            id: 'default',
            name: '管理员',
            admin: true,
            salt: '0' * 32,
            pinHash: '1' * 64,
          ).toJson()
          ..remove('comic')
          ..remove('followComic'),
        {
          'id': 'hongguo',
          'name': '红果',
          'admin': false,
          'sources': ['hongguo'],
          'download': true,
          'salt': '',
          'pinHash': '',
        },
      ]),
      'activeProfile': 'hongguo',
    });

    expect(store.configurationError, isNull);
    expect(store.profile.name, '红果');
    expect(store.canComic, isTrue);
    expect(store.canFollowComic, isTrue);
  });

  test('管理员可以关掉红果的漫画和追漫，重启后仍有效', () async {
    final store = await openStore();
    await store.saveProfile(
      id: 'default',
      name: '管理员',
      sources: [],
      download: true,
      pin: 'abcdef12',
    );
    await store.saveProfile(
      name: '红果',
      sources: ['hongguo'],
      download: true,
      comic: false,
      followComic: false,
    );
    final hongguo = store.profiles.firstWhere(
      (profile) => profile.name == '红果',
    );
    expect(hongguo.comic, isFalse);
    expect(hongguo.followComic, isFalse);
    expect(profileSummary(hongguo), contains('不可看漫画'));
    expect(profileSummary(hongguo), contains('不可看追漫'));

    await store.switchProfile(hongguo.id);
    expect(store.canComic, isFalse);
    expect(store.canFollowComic, isFalse);
    expect(store.canDownload, isTrue);

    final repository = NativeRepository()..access = store;
    await expectLater(
      repository.comicInvoke('sources'),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.message,
          'message',
          '当前用户没有此操作权限',
        ),
      ),
    );

    final restarted = await restartStore(store);
    expect(restarted.profile.name, '红果');
    expect(restarted.canComic, isFalse);
    expect(restarted.canFollowComic, isFalse);

    await restarted.switchProfile('default', pin: 'abcdef12');
    expect(restarted.canComic, isTrue);
    expect(restarted.canFollowComic, isTrue);
  });

  testWidgets('编辑用户时可以开关漫画和追漫', (tester) async {
    final store = (await tester.runAsync(() async {
      final opened = await openStore();
      await opened.saveProfile(
        id: 'default',
        name: '管理员',
        sources: [],
        download: true,
        pin: 'abcdef12',
      );
      await opened.saveProfile(
        name: '红果',
        sources: ['hongguo'],
        download: true,
      );
      return opened;
    }))!;
    final hongguo = store.profiles.firstWhere(
      (profile) => profile.name == '红果',
    );

    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => AppScope(
          repository: FakeRepository(),
          formFactor: FormFactor.window,
          store: store,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: UserEditor(store: store, profile: hongguo),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('允许漫画'), findsOneWidget);
    expect(find.text('允许追漫'), findsOneWidget);

    final comicSwitch = find.widgetWithText(SwitchListTile, '允许漫画');
    final followSwitch = find.widgetWithText(SwitchListTile, '允许追漫');
    await tester.ensureVisible(comicSwitch);
    await tester.tap(comicSwitch);
    await tester.ensureVisible(followSwitch);
    await tester.tap(followSwitch);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(comicSwitch).value, isFalse);
    expect(tester.widget<SwitchListTile>(followSwitch).value, isFalse);

    final saveButton = find.widgetWithText(FilledButton, '保存');
    await tester.ensureVisible(saveButton);
    tester.widget<FilledButton>(saveButton).onPressed!();
    await tester.pump();
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        final current = store.profiles.firstWhere(
          (profile) => profile.name == '红果',
        );
        if (!current.comic && !current.followComic) return;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    final saved = store.profiles.firstWhere((profile) => profile.name == '红果');
    expect(saved.comic, isFalse);
    expect(saved.followComic, isFalse);
    expect(saved.sources, ['hongguo']);
  });
}
