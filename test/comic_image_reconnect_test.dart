import 'dart:convert';
import 'dart:io';

import 'package:duanju_app/comic/comic_store.dart';
import 'package:duanju_app/comic/jm_client.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late Directory root;
  late HttpServer server;
  late JmClient client;
  var hits = 0;
  var failFirst = true;

  setUp(() async {
    HttpOverrides.global = null;
    root = await Directory.systemTemp.createTemp('comic-reconnect');
    hits = 0;
    failFirst = true;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      hits += 1;
      if (failFirst && hits == 1) {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
        return;
      }
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'jpeg');
      request.response.add(List<int>.filled(64, 7));
      await request.response.close();
    });
    client = JmClient(
      store: ComicStore(
        Directory('${root.path}${Platform.pathSeparator}comic'),
      ),
      repository: FakeRepository(),
      source: 'jmcomic',
    );
  });

  tearDown(() async {
    client.close();
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  test('image failure is logged before the connection is rebuilt', () async {
    final url =
        'http://127.0.0.1:${server.port}/media/albums/1499678_3x4.jpg?token=secret';
    final bytes = await client.loadCover(url);
    expect(bytes, hasLength(64));
    expect(hits, 2);

    final log = File(
      '${root.path}${Platform.pathSeparator}logs${Platform.pathSeparator}app.log',
    );
    expect(await log.exists(), isTrue);
    final line = (await log.readAsLines()).firstWhere(
      (item) => item.isNotEmpty,
    );
    final event = jsonDecode(line) as Map<String, dynamic>;
    expect(event['event'], 'comic_image_failed');
    expect(event['source'], 'jmcomic');
    expect(event['comicId'], '1499678');
    expect(event['message'], contains('HTTP 500'));
    expect(event['message'], isNot(contains('secret')));

    failFirst = false;
    final again = await client.loadCover(
      'http://127.0.0.1:${server.port}/media/photos/1499678/00002.jpg',
    );
    expect(again, hasLength(64));
  });

  test('a closed connection is rebuilt once and the image retries', () async {
    failFirst = false;
    client.debugDropConnection();
    final bytes = await client.loadCover(
      'http://127.0.0.1:${server.port}/media/photos/1499678/00001.jpg',
    );
    expect(bytes, hasLength(64));
    expect(hits, 1);

    final log = File(
      '${root.path}${Platform.pathSeparator}logs${Platform.pathSeparator}app.log',
    );
    final line = (await log.readAsLines()).firstWhere(
      (item) => item.isNotEmpty,
    );
    final event = jsonDecode(line) as Map<String, dynamic>;
    expect(event['source'], 'jmcomic');
    expect(event['comicId'], '1499678');
    expect('${event['message']}', isNotEmpty);
  });
}
