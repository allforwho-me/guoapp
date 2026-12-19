import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

int comicSegmentCount({
  required int scrambleId,
  required int albumId,
  required String fileStem,
}) {
  if (albumId < scrambleId) return 0;
  if (albumId < 268850) return 10;
  final divisor = albumId < 421926 ? 10 : 8;
  final digest = md5.convert('$albumId$fileStem'.codeUnits).toString();
  return (digest.codeUnitAt(digest.length - 1) % divisor) * 2 + 2;
}

String comicFileStem(String filename) {
  final slash = filename.replaceAll('\\', '/');
  final base = slash.split('/').last;
  final dot = base.lastIndexOf('.');
  return dot <= 0 ? base : base.substring(0, dot);
}

/// Decode and restitch a scrambled page off the UI isolate.
Future<Uint8List> descrambleComicInBackground(Uint8List bytes, int segments) {
  if (segments <= 1 || _gif(bytes)) return Future<Uint8List>.value(bytes);
  return Isolate.run(() => descrambleComic(bytes, segments));
}

Uint8List descrambleComic(Uint8List bytes, int segments) {
  if (segments <= 1 || _gif(bytes)) return bytes;
  final source = img.decodeImage(bytes);
  if (source == null) return bytes;
  final width = source.width;
  final height = source.height;
  if (width <= 0 || height < segments) return bytes;
  final output = img.Image(width: width, height: height);
  final remainder = height % segments;
  for (var i = 0; i < segments; i++) {
    var move = height ~/ segments;
    var sourceY = height - (move * (i + 1)) - remainder;
    var targetY = move * i;
    if (i == 0) {
      move += remainder;
    } else {
      targetY += remainder;
    }
    if (move <= 0 || sourceY < 0 || sourceY + move > height) continue;
    img.compositeImage(
      output,
      img.copyCrop(source, x: 0, y: sourceY, width: width, height: move),
      dstX: 0,
      dstY: targetY,
    );
  }
  return Uint8List.fromList(img.encodeJpg(output, quality: 90));
}

bool _gif(Uint8List bytes) =>
    bytes.length > 5 &&
    bytes[0] == 0x47 &&
    bytes[1] == 0x49 &&
    bytes[2] == 0x46;
