import 'dart:typed_data';

import 'package:duanju_app/comic/blocklist.dart';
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
      descrambleComic(Uint8List.fromList(img.encodeJpg(scrambled, quality: 100)), 2),
    );
    expect(restored, isNotNull);
    expect(restored!.getPixel(0, 0).r, lessThan(restored.getPixel(0, 9).r));
  });
}
