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
    this.savedTags = const [],
    this.onAddTag,
    this.onForgetTag,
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
  final List<String> savedTags;
  final ValueChanged<String>? onAddTag;
  final ValueChanged<String>? onForgetTag;
  final double? width;

  @override
  State<RecentSearchField> createState() => _RecentSearchFieldState();
}

class _RecentSearchFieldState extends State<RecentSearchField> {
  final _ownController = TextEditingController();
  final _ownFocus = FocusNode();
  final _tagInput = TextEditingController();
  final _overlay = OverlayPortalController()..show();
  final _link = LayerLink();
  final _tapGroup = Object();
  var _active = false;
  var _tagsOpen = false;

  TextEditingController get _controller => widget.controller ?? _ownController;
  FocusNode get _focus => widget.focusNode ?? _ownFocus;

  @override
  void dispose() {
    _ownController.dispose();
    _ownFocus.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  void _pick(String query) {
    _controller.text = query;
    _focus.unfocus();
    widget.onSubmitted(query);
  }

  void _fill(String tag) {
    _controller.value = TextEditingValue(
      text: tag,
      selection: TextSelection.collapsed(offset: tag.length),
    );
    widget.onChanged?.call(tag);
    setState(() {
      _tagsOpen = false;
      _active = true;
    });
    _focus.requestFocus();
  }

  void _addTag() {
    final tag = _tagInput.text.trim();
    if (tag.isEmpty) return;
    widget.onAddTag?.call(tag);
    _tagInput.clear();
  }

  Widget _panel({required double width, required Widget child}) =>
      CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomLeft,
        offset: const Offset(0, 4),
        child: Align(
          alignment: Alignment.topLeft,
          child: TapRegion(
            groupId: _tapGroup,
            child: TextFieldTapRegion(
              child: SizedBox(
                width: width,
                child: Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _history(double width) {
    if (_tagsOpen || !_active || widget.recentSearches.isEmpty) {
      return const SizedBox.shrink();
    }
    return _panel(
      width: width,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 6),
          children: [
            for (final query in widget.recentSearches)
              GestureDetector(
                onSecondaryTap: () => widget.onForgetSearch?.call(query),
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
    );
  }

  Widget _tags(double width) {
    if (!_tagsOpen) return const SizedBox.shrink();
    return _panel(
      width: width,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('saved-search-tag-input'),
                      controller: _tagInput,
                      decoration: const InputDecoration(
                        hintText: '添加标签',
                        isDense: true,
                        border: InputBorder.none,
                      ),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addTag(),
                    ),
                  ),
                  IconButton(
                    key: const Key('saved-search-tag-add'),
                    tooltip: '添加标签',
                    onPressed: _addTag,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            if (widget.savedTags.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('还没有收藏的标签'),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 6),
                  children: [
                    for (final tag in widget.savedTags)
                      GestureDetector(
                        onSecondaryTap: () => widget.onForgetTag?.call(tag),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.label_outline, size: 18),
                          title: Text(
                            tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _fill(tag),
                          onLongPress: () => widget.onForgetTag?.call(tag),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _overlayChild(double width) =>
      Stack(children: [_history(width), _tags(width)]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fieldWidth =
          widget.width ??
          (constraints.maxWidth.isFinite
              ? (constraints.maxWidth - 48).clamp(120.0, constraints.maxWidth)
              : 320.0);
      final field = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (_) => setState(() {
          _active = _focus.hasFocus;
          if (_focus.hasFocus) _tagsOpen = false;
        }),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _overlay,
            overlayChildBuilder: (context) => _overlayChild(fieldWidth),
            child: SizedBox(
              width: widget.width ?? fieldWidth,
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
      return TapRegion(
        groupId: _tapGroup,
        child: Row(
          mainAxisSize: widget.width == null
              ? MainAxisSize.max
              : MainAxisSize.min,
          children: [
            if (widget.width == null) Expanded(child: field) else field,
            IconButton(
              key: const Key('saved-search-tags-button'),
              tooltip: '收藏标签',
              onPressed: () => setState(() => _tagsOpen = !_tagsOpen),
              icon: Icon(
                _tagsOpen
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
            ),
          ],
        ),
      );
    },
  );
}
