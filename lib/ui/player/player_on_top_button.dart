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
        final icon = enabled ? Icons.push_pin_rounded : Icons.push_pin_outlined;
        return Semantics(
          label: label,
          button: true,
          excludeSemantics: true,
          child: _HoverScale(
            child: IconButton(
              onPressed: () => unawaited(_toggle()),
              tooltip: label,
              icon: ToggleIconSwitcher(child: Icon(icon, key: ValueKey(icon))),
              iconSize: 24,
              color: enabled ? colors.primary : Colors.white,
              style: IconButton.styleFrom(
                fixedSize: Size.square(size),
                overlayColor: Colors.transparent,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HoverScale extends StatefulWidget {
  const _HoverScale({required this.child});
  final Widget child;

  @override
  State<_HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<_HoverScale> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedScale(
      scale: _hovered ? 1.15 : 1,
      duration: const Duration(milliseconds: 120),
      child: widget.child,
    ),
  );
}
