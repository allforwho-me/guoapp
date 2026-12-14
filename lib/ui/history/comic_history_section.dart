import 'package:flutter/material.dart';

import '../../comic/blocklist.dart';
import '../../comic/comic_store.dart';
import '../../watch_history.dart';
import '../app_scope.dart';
import '../widgets/focus_ring.dart';
import '../widgets/status_view.dart';

/// 历史页「漫画」分区：按观看时间分组渲染漫画阅读记录，
/// 支持按书名过滤、单条删除与点击续读。
class ComicHistorySection extends StatelessWidget {
  const ComicHistorySection({
    super.key,
    required this.progress,
    required this.query,
    required this.onOpen,
    required this.onForget,
  });

  final List<ComicProgress> progress;
  final String query;
  final ValueChanged<ComicProgress> onOpen;
  final ValueChanged<ComicProgress> onForget;

  @override
  Widget build(BuildContext context) {
    final needle = query.trim().toLowerCase();
    final allowed = [
      for (final row in progress)
        if (!comicBlocked([row.title])) row,
    ];
    final rows = [
      for (final row in allowed)
        if (needle.isEmpty || row.title.toLowerCase().contains(needle)) row,
    ];
    if (rows.isEmpty) {
      return StatusView(
        icon: progress.isEmpty
            ? Icons.menu_book_outlined
            : Icons.search_off_rounded,
        title: progress.isEmpty ? '还没有漫画观看记录' : '没有匹配的漫画记录',
      );
    }
    final now = DateTime.now();
    final groups = <WatchPeriod, List<ComicProgress>>{};
    for (final row in rows) {
      groups
          .putIfAbsent(
            WatchPeriod.of(DateTime.fromMillisecondsSinceEpoch(row.at), now),
            () => [],
          )
          .add(row);
    }
    final sections = [
      for (final period in WatchPeriod.values)
        if (groups[period] case final list? when list.isNotEmpty)
          (period, list),
    ];
    final inset = switch (AppScope.formFactorOf(context)) {
      FormFactor.phone => 16.0,
      FormFactor.television => televisionInset,
      FormFactor.pad || FormFactor.window => 24.0,
    };
    return ListView(
      padding: EdgeInsets.fromLTRB(inset, 4, inset, 24),
      children: [
        for (final (period, list) in sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
            child: Semantics(
              header: true,
              child: Text(
                period.label,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          for (final row in list) _item(context, row),
        ],
      ],
    );
  }

  Widget _item(BuildContext context, ComicProgress row) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FocusRing(
        radius: 12,
        child: Material(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: const Icon(Icons.menu_book_rounded),
            title: Text(
              row.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('续读：第 ${row.page + 1} 页'),
            trailing: IconButton(
              tooltip: '删除',
              onPressed: () => onForget(row),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
            onTap: () => onOpen(row),
          ),
        ),
      ),
    );
  }
}
