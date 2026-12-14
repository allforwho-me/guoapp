import 'package:flutter/widgets.dart';

import '../../comic/comic_controller.dart';

/// 向 widget 树暴露共享 [ComicController]。
///
/// 挂在 `MaterialApp.builder` 内、根 Navigator 之上，因此 root 与非 root
/// 页面（如「我的 → 观看记录」推入的 [HistoryPage]）都能取到同一实例。
class ComicContext extends InheritedNotifier<ComicController> {
  const ComicContext({
    super.key,
    required ComicController controller,
    required super.child,
  }) : super(notifier: controller);

  static ComicController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'ComicContext.of() 上方没有挂载 ComicContext');
    return controller!;
  }

  static ComicController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComicContext>()?.notifier;
}
