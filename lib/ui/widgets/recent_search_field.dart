import 'package:flutter/material.dart';

import 'letter_keyboard.dart';
import 'search_field.dart';

class RecentSearchField extends StatefulWidget {
  const RecentSearchField({
    super.key,
    required this.hint,
    required this.onSubmitted,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.autofocus = false,
    this.height = 40,
    this.letterKeyboard = false,
    this.matches,
    this.recentSearches = const [],
    this.onForgetSearch,
    this.width,
  });
  final String hint;
  final ValueChanged<String> onSubmitted;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final double height;
  final bool letterKeyboard;
  final TitleMatches? matches;
  final List<String> recentSearches;
  final ValueChanged<String>? onForgetSearch;
  final double? width;

  @override
  State<RecentSearchField> createState() => _RecentSearchFieldState();
}

class _RecentSearchFieldState extends State<RecentSearchField> {
  final _ownController = TextEditingController();
  final _ownFocus = FocusNode();
  final _overlay = OverlayPortalController()..show();
  final _link = LayerLink();
  var _active = false;

  TextEditingController get _controller => widget.controller ?? _ownController;
  FocusNode get _focus => widget.focusNode ?? _ownFocus;

  @override
  void dispose() {
    _ownController.dispose();
    _ownFocus.dispose();
    super.dispose();
  }

  void _pick(String query) {
    _controller.text = query;
    _focus.unfocus();
    widget.onSubmitted(query);
  }

  Widget _options(BuildContext context, double width) {
    if (!_active || widget.recentSearches.isEmpty) {
      return const SizedBox.shrink();
    }
    return CompositedTransformFollower(
      link: _link,
      showWhenUnlinked: false,
      targetAnchor: Alignment.bottomLeft,
      offset: const Offset(0, 4),
      child: Align(
        alignment: Alignment.topLeft,
        child: TextFieldTapRegion(
          child: SizedBox(
            width: width,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    for (final query in widget.recentSearches)
                      GestureDetector(
                        onSecondaryTap: () =>
                            widget.onForgetSearch?.call(query),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.history_rounded, size: 18),
                          title: Text(
                            query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _pick(query),
                          onLongPress: () => widget.onForgetSearch?.call(query),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width =
          widget.width ??
          (constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0);
      return Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) => setState(() => _active = value),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _overlay,
            overlayChildBuilder: (context) => _options(context, width),
            child: SizedBox(
              width: widget.width,
              child: SearchField(
                hint: widget.hint,
                controller: _controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                height: widget.height,
                letterKeyboard: widget.letterKeyboard,
                matches: widget.matches,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
              ),
            ),
          ),
        ),
      );
    },
  );
}
