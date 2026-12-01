import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../tag_filter.dart';

class TagFilterBar extends StatefulWidget {
  const TagFilterBar({
    super.key,
    required this.sourceId,
    required this.filter,
    required this.tags,
    required this.inset,
  });

  final String sourceId;
  final TagFilter filter;
  final List<String> tags;
  final double inset;

  @override
  State<TagFilterBar> createState() => _TagFilterBarState();
}

class _TagFilterBarState extends State<TagFilterBar> {
  final _search = TextEditingController();
  final _chips = ScrollController();
  String _query = '';
  var _expanded = false;

  @override
  void didUpdateWidget(TagFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceId != widget.sourceId) {
      _search.clear();
      _query = '';
      _expanded = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _chips.dispose();
    super.dispose();
  }

  void _onTagWheel(PointerSignalEvent event) {
    if (_expanded || event is! PointerScrollEvent || !_chips.hasClients) return;
    final wheel = event.scrollDelta;
    final delta = wheel.dx != 0 ? wheel.dx : wheel.dy;
    if (delta == 0) return;
    final position = _chips.position;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (
      PointerSignalEvent signal,
    ) {
      if (!_chips.hasClients) return;
      _chips.position.pointerScroll(delta);
      if (signal is PointerScrollEvent) {
        signal.respond(allowPlatformDefault: false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tags.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final needle = _query.toLowerCase();
    final shown = needle.isEmpty
        ? widget.tags
        : [
            for (final tag in widget.tags)
              if (tag.toLowerCase().contains(needle)) tag,
          ];
    final closed = widget.filter.closedCount(widget.sourceId);
    return Material(
      color: colors.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(widget.inset, 8, widget.inset, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  closed == 0 ? '标签' : '标签 · 已关闭 $closed',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: SizedBox(
                        height: 34,
                        width: double.infinity,
                        child: TextField(
                          controller: _search,
                          onChanged: (value) =>
                              setState(() => _query = value.trim()),
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: '搜索标签',
                            hintStyle: TextStyle(color: colors.onSurfaceVariant),
                            prefixIcon: const Icon(Icons.search_rounded, size: 18),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => widget.filter.selectAll(widget.sourceId),
                  child: const Text('全选'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () =>
                      widget.filter.selectNone(widget.sourceId, widget.tags),
                  child: const Text('全不选'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? '收起' : '展开'),
                ),
              ],
            ),
            if (_query.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  shown.isEmpty
                      ? '没有匹配的标签，已选开关保持不变'
                      : '找到 ${shown.length} 个标签，已选开关保持不变',
                  style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 6),
            if (shown.isEmpty)
              const SizedBox.shrink()
            else if (_expanded)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final tag in shown) _chip(colors, tag)],
              )
            else
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerSignal: _onTagWheel,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      controller: _chips,
                      scrollDirection: Axis.horizontal,
                      itemCount: shown.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 6),
                      itemBuilder: (context, index) =>
                          _chip(colors, shown[index]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(ColorScheme colors, String tag) {
    final on = widget.filter.isOn(widget.sourceId, tag);
    return FilterChip(
      label: Text(tag),
      selected: on,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        fontSize: 12,
        color: on ? colors.onPrimary : colors.onSurfaceVariant,
      ),
      selectedColor: colors.primary,
      backgroundColor: colors.surfaceContainerHighest,
      side: BorderSide(color: on ? colors.primary : colors.outlineVariant),
      onSelected: (selected) =>
          widget.filter.setOn(widget.sourceId, tag, selected),
    );
  }
}
