import 'dart:async';

import 'package:flutter/material.dart';

import '../../window_on_top.dart';
import '../widgets/motion/motion_widgets.dart';

class PlayerOnTopButton extends StatelessWidget {
  const PlayerOnTopButton({super.key, this.size = 44});
  final double size;

  static bool get available => windowOnTopSupported;

  Future<void> _toggle() async {
    try {
      await setWindowOnTop(!windowOnTop.value);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!available) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder(
      valueListenable: windowOnTop,
      builder: (context, enabled, _) {
        final label = enabled ? '取消置顶' : '置于顶部';
        return Semantics(
          label: label,
          button: true,
          excludeSemantics: true,
          child: IconButton(
            onPressed: () => unawaited(_toggle()),
            tooltip: label,
            icon: ToggleIconSwitcher(
              child: Icon(
                enabled ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                key: ValueKey(enabled),
              ),
            ),
            iconSize: 24,
            color: enabled ? colors.primary : Colors.white,
            style: IconButton.styleFrom(
              fixedSize: Size.square(size),
              overlayColor: Colors.transparent,
            ),
          ),
        );
      },
    );
  }
}
