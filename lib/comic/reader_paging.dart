import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which page space should treat as the current one.
///
/// A page whose top is still near the top of the viewport stays current, so
/// the first press moves on. After a short page has been centered, the
/// leftover of the previous page is ignored and the page nearest the middle
/// of the viewport is current.
int comicCurrentPage({
  required double offset,
  required double viewport,
  required List<double> heights,
}) {
  if (heights.isEmpty) return 0;
  final center = offset + viewport / 2;
  var top = 0.0;
  var closest = 0;
  var closestDist = double.infinity;
  for (var i = 0; i < heights.length; i++) {
    final height = heights[i];
    if (height <= 0) continue;
    final fraction = height * 0.35;
    final lead = fraction < 48 ? (height < 48 ? height : 48.0) : fraction;
    if (offset + 0.5 >= top && offset <= top + lead) return i;
    final dist = (top + height / 2 - center).abs();
    if (dist < closestDist) {
      closestDist = dist;
      closest = i;
    }
    top += height;
  }
  return closest;
}

/// How far to move the scroll offset when one page changes height.
///
/// A page that ends at or above the viewport top shifts everything the reader
/// is looking at, so the offset moves with it. A page that shrinks out from
/// under the viewport top does the same, which keeps the reader on that page
/// instead of dropping onto the next one. Growth inside the current page stays
/// put, because the extra pixels are below the anchor.
double comicScrollCorrection({
  required double pageTop,
  required double oldHeight,
  required double newHeight,
  required double offset,
}) {
  final delta = newHeight - oldHeight;
  if (delta == 0 || pageTop >= offset) return 0;
  final entirelyAbove = pageTop + oldHeight <= offset + 0.5;
  final anchorFallsOut = offset > pageTop + newHeight;
  if (entirelyAbove || anchorFallsOut) return delta;
  return 0;
}

/// Collects height changes for the pages laid out in one pass.
///
/// [ComicPagePhysics] applies the total at the end of that pass, so every page
/// corrects against the same scroll offset.
class ComicPageAnchor {
  double _pending = 0;

  void record({
    required double pixels,
    required double pageTop,
    required double oldHeight,
    required double newHeight,
  }) {
    _pending += comicScrollCorrection(
      pageTop: pageTop,
      oldHeight: oldHeight,
      newHeight: newHeight,
      offset: pixels,
    );
  }

  double take() {
    final value = _pending;
    _pending = 0;
    return value;
  }
}

/// Applies a [ComicPageAnchor] correction when a page changes height.
class ComicPagePhysics extends ScrollPhysics {
  const ComicPagePhysics({required this.anchor, super.parent});

  final ComicPageAnchor anchor;

  @override
  ComicPagePhysics applyTo(ScrollPhysics? ancestor) {
    return ComicPagePhysics(anchor: anchor, parent: buildParent(ancestor));
  }

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final base = super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
    final correction = anchor.take();
    if (correction == 0) return base;
    final limit = newPosition.maxScrollExtent;
    final next = base + correction;
    if (next < newPosition.minScrollExtent) return newPosition.minScrollExtent;
    if (limit.isFinite && next > limit) return limit;
    return next;
  }
}

/// Keeps the reader on the same page when this slot's height changes.
class ComicPageSlot extends SingleChildRenderObjectWidget {
  const ComicPageSlot({super.key, required this.anchor, required super.child});

  final ComicPageAnchor anchor;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderComicPageSlot(anchor);
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderComicPageSlot).anchor = anchor;
  }
}

class _RenderComicPageSlot extends RenderProxyBox {
  _RenderComicPageSlot(this.anchor);

  ComicPageAnchor anchor;
  double? _height;

  @override
  void performLayout() {
    final previous = _height;
    super.performLayout();
    final height = size.height;
    final top = _pageTop();
    final viewport = RenderAbstractViewport.maybeOf(this);
    if (previous != null &&
        top != null &&
        (height - previous).abs() > 0.5 &&
        viewport is RenderViewport) {
      anchor.record(
        pixels: viewport.offset.pixels,
        pageTop: top,
        oldHeight: previous,
        newHeight: height,
      );
    }
    _height = height;
  }

  double? _pageTop() {
    RenderObject? node = this;
    while (node != null) {
      final data = node.parentData;
      if (data is SliverLogicalParentData && data.layoutOffset != null) {
        return data.layoutOffset;
      }
      node = node.parent;
    }
    return null;
  }
}

/// Scroll offset that places [pageTop]/[pageHeight] in the middle of [viewport].
double comicCenteredOffset({
  required double pageTop,
  required double pageHeight,
  required double viewport,
  required double maxExtent,
}) {
  final raw = pageTop + pageHeight / 2 - viewport / 2;
  final limit = maxExtent < 0 ? 0.0 : maxExtent;
  if (raw < 0) return 0;
  if (raw > limit) return limit;
  return raw;
}
