import 'dart:math' as math;

/// Width of a tile in logical pixels before any scaling. The height follows
/// from the aspect ratio.
const double lensTileWidth = 150;

/// How many tiles each zoom level shows: as many as fit at that tile size,
/// then all of them.
///
/// The result is strictly increasing and always ends with [total].
List<int> planLevels({
  required int total,
  required double width,
  required double height,
  required double aspectRatio,
  required List<double> levelFactors,
  required double minTileWidth,
  required double maxTileWidth,
}) {
  final base = math.max(
    minTileWidth,
    math.min(maxTileWidth, math.min(width, height) / 4.2),
  );
  final counts = <int>[];
  for (final factor in levelFactors) {
    final cellWidth = base * factor;
    if (!(cellWidth > 0)) continue;
    final fit =
        (width / cellWidth).floor() *
        (height / (cellWidth / aspectRatio)).floor();
    final count = math.min(total, fit);
    if (count > (counts.isEmpty ? 0 : counts.last) && count < total) {
      counts.add(count);
    }
  }
  counts.add(total);
  return counts;
}

/// The matrix that holds the tiles of one zoom level.
class LensGrid {
  /// Creates a grid.
  const LensGrid({
    required this.columns,
    required this.rows,
    required this.cellWidth,
    required this.cellHeight,
    required this.originX,
    required this.originY,
    required this.scale,
  });

  /// Number of columns.
  final int columns;

  /// Number of rows.
  final int rows;

  /// Width of a cell.
  final double cellWidth;

  /// Height of a cell.
  final double cellHeight;

  /// Left edge of the first cell.
  final double originX;

  /// Top edge of the first cell.
  final double originY;

  /// Scale that brings a tile of [lensTileWidth] to its resting size.
  final double scale;

  /// Centre of the tile at [index].
  ({double x, double y}) centre(int index) => (
    x: originX + ((index % columns) + 0.5) * cellWidth,
    y: originY + ((index ~/ columns) + 0.5) * cellHeight,
  );
}

/// The matrix that fits [count] tiles into the stage, centred.
LensGrid computeGrid({
  required int count,
  required double stageWidth,
  required double stageHeight,
  required double aspectRatio,
  required double padding,
  required double tileFill,
  required double maxCellWidth,
}) {
  final pad = math.min(stageWidth, stageHeight) * padding;
  final width = math.max(1.0, stageWidth - pad * 2);
  final height = math.max(1.0, stageHeight - pad * 2);
  final ratio = 1 / aspectRatio;
  final n = math.max(1, count);
  var columns = math.max(1, math.sqrt((n * width * ratio) / height).ceil());
  var rows = (n / columns).ceil();
  while (rows * (width / columns) * ratio > height) {
    columns++;
    rows = (n / columns).ceil();
  }
  final cellWidth = math.min(width / columns, maxCellWidth);
  final cellHeight = cellWidth * ratio;
  return LensGrid(
    columns: columns,
    rows: rows,
    cellWidth: cellWidth,
    cellHeight: cellHeight,
    originX: (stageWidth - columns * cellWidth) / 2,
    originY: (stageHeight - rows * cellHeight) / 2,
    scale: (cellWidth * tileFill) / lensTileWidth,
  );
}

/// Size and strength of the lens.
class Lens {
  /// Creates a lens.
  const Lens({required this.radius, required this.peak, required this.spread});

  /// Radius of the lens in logical pixels.
  final double radius;

  /// Scale factor of a tile in the exact middle of the lens.
  final double peak;

  /// How far neighbours are pushed away from the middle.
  final double spread;
}

/// Size and strength of the lens for the current stage and tile size.
Lens computeLens({
  required double stageWidth,
  required double stageHeight,
  required double cellWidth,
  required double tileFill,
  required double lensRadius,
  required double lensMaxSize,
}) {
  final radius = math.max(
    math.min(stageWidth, stageHeight) * lensRadius,
    cellWidth * 1.2,
  );
  // The tile under the lens grows to about two thirds of the circle, never below 1.25x.
  final peak = math.max(
    1.25,
    math.min(radius * 1.3, lensMaxSize) / (cellWidth * tileFill),
  );
  // The larger the tiles grow, the further their neighbours have to move away.
  final spread = math.max(1.0, math.min(3.2, peak * 0.62));
  return Lens(radius: radius, peak: peak, spread: spread);
}

/// Where a tile is drawn: its centre and its scale.
class LensPlacement {
  /// Creates a placement.
  const LensPlacement(this.x, this.y, this.s);

  /// Horizontal centre.
  final double x;

  /// Vertical centre.
  final double y;

  /// Scale.
  final double s;
}

/// Where a tile is drawn once the lens is applied.
///
/// [power] runs from 0 (lens off) to 1 (lens fully on).
LensPlacement applyLens(
  LensPlacement tile,
  double lensX,
  double lensY,
  Lens lens,
  double power,
) {
  if (power <= 0.002) return tile;
  final dx = tile.x - lensX;
  final dy = tile.y - lensY;
  final distance = math.sqrt(dx * dx + dy * dy);
  if (distance >= lens.radius) return tile;
  final k = 1 - distance / lens.radius;
  final s = tile.s * (1 + (lens.peak - 1) * math.pow(k, 2.6) * power);
  if (distance <= 0.01) return LensPlacement(tile.x, tile.y, s);
  // Neighbours are pushed outwards so the enlarged tiles fan out instead of stacking.
  final far = math.min(
    distance * (1 + (lens.spread - 1) * math.pow(k, 1.5)),
    distance + (lens.radius - distance) * 0.92,
  );
  final push = ((far - distance) * power) / distance;
  return LensPlacement(tile.x + dx * push, tile.y + dy * push, s);
}

/// Index of the point nearest to ([x], [y]) among the first [count] points, or
/// -1 when there are none.
int nearestIndex(
  List<({double x, double y})> points,
  int count,
  double x,
  double y,
) {
  var best = -1;
  var bestDistance = double.infinity;
  final n = math.min(count, points.length);
  for (var i = 0; i < n; i++) {
    final p = points[i];
    final d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y);
    if (d < bestDistance) {
      bestDistance = d;
      best = i;
    }
  }
  return best;
}
