import 'dart:io';
import 'dart:typed_data';

import 'package:duanju_app/comic/blocklist.dart';
import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/comic/image_decode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('blocked words are rejected and ordinary titles stay', () {
    expect(comicBlocked(['校园日常', '全彩']), isFalse);
    expect(comicBlocked(['某本 萝莉 故事']), isTrue);
    expect(comicBlocked(['schoolgirl special']), isTrue);
    expect(comicBlocked(['普通标题']), isFalse);
  });

  test('segment count follows the album id bands', () {
    expect(
      comicSegmentCount(scrambleId: 220980, albumId: 100, fileStem: '00001'),
      0,
    );
    expect(
      comicSegmentCount(scrambleId: 220980, albumId: 230000, fileStem: '00001'),
      10,
    );
    final newer = comicSegmentCount(
      scrambleId: 220980,
      albumId: 500000,
      fileStem: '00001',
    );
    expect(newer.isEven, isTrue);
    expect(newer, greaterThanOrEqualTo(2));
    expect(newer, lessThanOrEqualTo(16));
  });

  test('descramble puts the strips back in reading order', () {
    final original = img.Image(width: 4, height: 10);
    for (var y = 0; y < 10; y++) {
      img.fillRect(
        original,
        x1: 0,
        y1: y,
        x2: 3,
        y2: y,
        color: img.ColorRgb8(y * 20, 0, 0),
      );
    }
    final scrambled = img.Image(width: 4, height: 10);
    img.compositeImage(
      scrambled,
      img.copyCrop(original, x: 0, y: 5, width: 4, height: 5),
      dstY: 0,
    );
    img.compositeImage(
      scrambled,
      img.copyCrop(original, x: 0, y: 0, width: 4, height: 5),
      dstY: 5,
    );
    final restored = img.decodeImage(
      descrambleComic(
        Uint8List.fromList(img.encodeJpg(scrambled, quality: 100)),
        2,
      ),
    );
    expect(restored, isNotNull);
    expect(restored!.getPixel(0, 0).r, lessThan(restored.getPixel(0, 9).r));
  });

  test('descramble in the background matches the same page', () async {
    final original = img.Image(width: 4, height: 10);
    for (var y = 0; y < 10; y++) {
      img.fillRect(
        original,
        x1: 0,
        y1: y,
        x2: 3,
        y2: y,
        color: img.ColorRgb8(y * 20, 0, 0),
      );
    }
    final scrambled = img.Image(width: 4, height: 10);
    img.compositeImage(
      scrambled,
      img.copyCrop(original, x: 0, y: 5, width: 4, height: 5),
      dstY: 0,
    );
    img.compositeImage(
      scrambled,
      img.copyCrop(original, x: 0, y: 0, width: 4, height: 5),
      dstY: 5,
    );
    final bytes = Uint8List.fromList(img.encodeJpg(scrambled, quality: 100));
    final direct = descrambleComic(bytes, 2);
    final background = await descrambleComicInBackground(bytes, 2);
    expect(background, direct);
    expect(await descrambleComicInBackground(bytes, 1), bytes);
  });

  test('favorite round trip keeps the fields used to open it again', () {
    const row = ComicFavorite(
      id: '12',
      title: '示例',
      author: '作者',
      cover: 'https://example.invalid/a.jpg',
      tags: ['校园', '全彩'],
      at: 7,
    );
    final again = ComicFavorite.fromJson(row.toJson());
    expect(again, isNotNull);
    expect(again!.id, row.id);
    expect(again.title, row.title);
    expect(again.author, row.author);
    expect(again.cover, row.cover);
    expect(again.tags, row.tags);
    expect(again.at, 7);
    expect(again.source, 'jmcomic');
    expect(ComicFavorite.fromJson({'title': '没有编号'}), isNull);
  });

  test('favorites from different sites keep the same book id', () async {
    final directory = await Directory.systemTemp.createTemp('comic-sources');
    final store = ComicStore(directory);
    const shared = ComicFavorite(
      id: '1',
      title: '甲',
      author: '',
      cover: '',
      tags: [],
      at: 1,
    );
    await store.setFavorite(shared, true);
    await store.setFavorite(
      const ComicFavorite(
        id: '1',
        title: '乙',
        author: '',
        cover: '',
        tags: [],
        at: 2,
        source: 'copymanga',
      ),
      true,
    );
    expect((await store.favorites()).map((row) => row.source).toSet(), {
      'jmcomic',
      'copymanga',
    });
    await store.setFavorite(shared, false);
    expect((await store.favorites()).single.source, 'copymanga');
    await directory.delete(recursive: true);
  });
}
