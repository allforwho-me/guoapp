import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../comic/jm_client.dart';

/// 从 [JmClient] 加载并展示漫画封面（带缓存），供漫画页与追漫页复用。
class ComicCover extends StatefulWidget {
  const ComicCover({super.key, required this.client, required this.url});

  final JmClient client;
  final String url;

  @override
  State<ComicCover> createState() => _ComicCoverState();
}

class _ComicCoverState extends State<ComicCover> {
  late final Future<Uint8List?> _image = _load();

  Future<Uint8List?> _load() async {
    try {
      return await widget.client.loadCover(widget.url);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(child: Icon(Icons.menu_book_outlined));
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
        );
      },
    );
  }
}
