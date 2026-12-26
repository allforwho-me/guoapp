import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

const windowOnTopPreferenceKey = 'windowOnTop';

final windowOnTop = ValueNotifier(false);

bool get windowOnTopSupported => Platform.isWindows || Platform.isMacOS;

Future<void> restoreWindowOnTop() async {
  final preferences = await SharedPreferences.getInstance();
  windowOnTop.value = preferences.getBool(windowOnTopPreferenceKey) ?? false;
  await applyWindowOnTop();
}

Future<void> applyWindowOnTop() async {
  if (!windowOnTop.value) return;
  try {
    await windowManager.setAlwaysOnTop(true);
  } catch (_) {}
}

Future<void> setWindowOnTop(bool enabled) async {
  await windowManager.setAlwaysOnTop(enabled);
  final preferences = await SharedPreferences.getInstance();
  await preferences.setBool(windowOnTopPreferenceKey, enabled);
  windowOnTop.value = enabled;
}
