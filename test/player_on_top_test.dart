import 'package:duanju_app/ui/player/player_on_top_button.dart';
import 'package:duanju_app/window_on_top.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('window_manager');
  final alwaysOnTop = <bool>[];

  setUp(() {
    alwaysOnTop.clear();
    windowOnTop.value = false;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'setAlwaysOnTop') {
            alwaysOnTop.add(call.arguments['isAlwaysOnTop'] as bool);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    windowOnTop.value = false;
  });

  testWidgets('播放页可以开关置于顶部，重启后仍保持', (tester) async {
    expect(PlayerOnTopButton.available, isTrue);

    const primary = Color(0xFF80CBC4);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: const ColorScheme.dark(primary: primary)),
        home: const Scaffold(
          backgroundColor: Colors.black,
          body: PlayerOnTopButton(),
        ),
      ),
    );

    expect(find.bySemanticsLabel('置于顶部'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).color,
      Colors.white,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.push_pin_outlined)).icon,
      Icons.push_pin_outlined,
    );
    expect(
      IconTheme.of(tester.element(find.byIcon(Icons.push_pin_outlined))).size,
      24,
    );

    await tester.tap(find.bySemanticsLabel('置于顶部'));
    await tester.pumpAndSettle();

    expect(windowOnTop.value, isTrue);
    expect(alwaysOnTop, [true]);
    expect(find.bySemanticsLabel('取消置顶'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);
    expect(tester.widget<IconButton>(find.byType(IconButton)).color, primary);
    expect(
      (await SharedPreferences.getInstance()).getBool(windowOnTopPreferenceKey),
      isTrue,
    );

    windowOnTop.value = false;
    await restoreWindowOnTop();
    await tester.pump();

    expect(windowOnTop.value, isTrue);
    expect(alwaysOnTop, [true, true]);
    expect(find.bySemanticsLabel('取消置顶'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('取消置顶'));
    await tester.pumpAndSettle();

    expect(windowOnTop.value, isFalse);
    expect(alwaysOnTop.last, isFalse);
    expect(find.bySemanticsLabel('置于顶部'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).color,
      Colors.white,
    );
    expect(
      (await SharedPreferences.getInstance()).getBool(windowOnTopPreferenceKey),
      isFalse,
    );
  });
}
