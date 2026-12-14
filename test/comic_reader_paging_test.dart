import 'package:duanju_app/comic/reader_paging.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the page at the top of the viewport is current', () {
    expect(
      comicCurrentPage(offset: 0, viewport: 800, heights: [1000, 1000, 1000]),
      0,
    );
  });

  test('a centered short page stays current when the previous tail still shows', () {
    // Pages are 400px. Centering the second page in an 800px viewport
    // leaves the scroll offset at 200, so the first page still peeks in.
    expect(
      comicCurrentPage(offset: 200, viewport: 800, heights: [400, 400, 400]),
      1,
    );
    expect(
      comicCenteredOffset(
        pageTop: 400,
        pageHeight: 400,
        viewport: 800,
        maxExtent: 2000,
      ),
      200,
    );
  });

  test('centering a tall page lands inside that page, and the next press moves on', () {
    final offset = comicCenteredOffset(
      pageTop: 1000,
      pageHeight: 1000,
      viewport: 800,
      maxExtent: 4000,
    );
    expect(offset, 1100);
    expect(
      comicCurrentPage(offset: offset, viewport: 800, heights: [1000, 1000, 1000]),
      1,
    );
  });

  test('the centered offset stays inside the scroll range', () {
    expect(
      comicCenteredOffset(
        pageTop: 0,
        pageHeight: 200,
        viewport: 800,
        maxExtent: 5000,
      ),
      0,
    );
    expect(
      comicCenteredOffset(
        pageTop: 4800,
        pageHeight: 400,
        viewport: 800,
        maxExtent: 4600,
      ),
      4600,
    );
  });
}
