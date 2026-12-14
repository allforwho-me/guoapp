import 'dart:async';

import 'package:flutter/material.dart';

import '../../comic/comic_controller.dart';
import '../widgets/choice_panel.dart';
import 'comic_context.dart';

Future<void> pickComicSource(BuildContext anchor) async {
  var comic = ComicContext.of(anchor);
  if (comic.sites.isEmpty &&
      (!comic.sitesKnown || comic.status == ComicStatus.loading)) {
    await comic.whenSitesKnown();
    if (!anchor.mounted) return;
    comic = ComicContext.of(anchor);
  }
  if (comic.sites.isEmpty) {
    ScaffoldMessenger.maybeOf(
      anchor,
    )?.showSnackBar(const SnackBar(content: Text('还没有可切换的漫画站源')));
    return;
  }
  final value = await showChoicePanel<String>(
    context: anchor,
    title: '漫画站源',
    options: [for (final site in comic.sites) ChoiceOption(site.id, site.name)],
    selected: comic.sourceId,
    grid: ChoiceGrid.sources,
  );
  if (value == null || value == comic.sourceId) return;
  await comic.select(value);
}

class ComicSourceButton extends StatelessWidget {
  const ComicSourceButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '切换站源',
      onPressed: () => unawaited(pickComicSource(context)),
      icon: const Icon(Icons.public_rounded),
    );
  }
}
