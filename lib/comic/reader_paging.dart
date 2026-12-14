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
