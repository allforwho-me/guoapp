import 'package:duanju_app/comic/reader_paging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the page at the top of the viewport is current', () {
    expect(
      comicCurrentPage(offset: 0, viewport: 800, heights: [1000, 1000, 1000]),
      0,
    );
  });

  test(
    'a centered short page stays current when the previous tail still shows',
    () {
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
    },
  );

  test(
    'centering a tall page lands inside that page, and the next press moves on',
    () {
      final offset = comicCenteredOffset(
        pageTop: 1000,
        pageHeight: 1000,
        viewport: 800,
        maxExtent: 4000,
      );
      expect(offset, 1100);
      expect(
        comicCurrentPage(
          offset: offset,
          viewport: 800,
          heights: [1000, 1000, 1000],
        ),
        1,
      );
    },
  );

  test('a shrinking page under the viewport keeps the reader on that page', () {
    // Scrolled into the bottom of a tall placeholder. The real page is shorter,
    // so without a correction the same offset lands on the next page.
    expect(
      comicScrollCorrection(
        pageTop: 0,
        oldHeight: 1000,
        newHeight: 400,
        offset: 900,
      ),
      -600,
    );
    expect(900 + -600, lessThan(400));
  });

  test('a page that only grows below the anchor does not move the offset', () {
    expect(
      comicScrollCorrection(
        pageTop: 0,
        oldHeight: 500,
        newHeight: 1400,
        offset: 100,
      ),
      0,
    );
  });

  test(
    'pages above the viewport move the offset by their full height change',
    () {
      expect(
        comicScrollCorrection(
          pageTop: 0,
          oldHeight: 800,
          newHeight: 500,
          offset: 1600,
        ),
        -300,
      );
    },
  );

  testWidgets('scrolling into a page that then shrinks stays on that page', (
    tester,
  ) async {
    final anchor = ComicPageAnchor();
    final height = ValueNotifier<double>(1000);
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (context, pageHeight, _) {
            return ListView(
              controller: controller,
              physics: ComicPagePhysics(anchor: anchor),
              children: [
                ComicPageSlot(
                  anchor: anchor,
                  child: SizedBox(key: const Key('page'), height: pageHeight),
                ),
                const SizedBox(height: 1000),
                const SizedBox(height: 1000),
              ],
            );
          },
        ),
      ),
    );
    controller.jumpTo(900);
    await tester.pump();

    height.value = 400;
    await tester.pump();

    expect(controller.offset, 300);
    expect(tester.getTopLeft(find.byKey(const Key('page'))).dy, -300);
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
