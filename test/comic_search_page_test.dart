import 'package:duanju_app/comic/jm_client.dart';
import 'package:flutter_test/flutter_test.dart';

ComicBook book(String id) => ComicBook(
  id: id,
  title: id,
  author: '',
  tags: const [],
  cover: '',
);

void main() {
  test('a repeated search page adds nothing', () {
    final current = [book('1'), book('2')];
    expect(comicFreshBooks(current, [book('1'), book('2')]), isEmpty);
  });

  test('only new books are appended, including repeats inside one page', () {
    final fresh = comicFreshBooks(
      [book('1')],
      [book('1'), book('2'), book('2'), book('3')],
    );
    expect([for (final item in fresh) item.id], ['2', '3']);
  });
}
