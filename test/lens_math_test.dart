import 'package:flutter_lens_wall/flutter_lens_wall.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('planLevels', () {
    test('is strictly increasing and ends at the total', () {
      final counts = planLevels(
        total: 60,
        width: 800,
        height: 600,
        aspectRatio: 1.5,
        levelFactors: const [1, 0.62, 0.4],
        minTileWidth: 72,
        maxTileWidth: 150,
      );
      expect(counts.last, 60);
      for (var i = 1; i < counts.length; i++) {
        expect(counts[i], greaterThan(counts[i - 1]));
      }
    });

    test('a small total gives one level', () {
      final counts = planLevels(
        total: 3,
        width: 800,
        height: 600,
        aspectRatio: 1.5,
        levelFactors: const [1, 0.62, 0.4],
        minTileWidth: 72,
        maxTileWidth: 150,
      );
      expect(counts.last, 3);
    });
  });

  group('computeGrid', () {
    final grid = computeGrid(
      count: 12,
      stageWidth: 800,
      stageHeight: 600,
      aspectRatio: 1.5,
      padding: 0.05,
      tileFill: 0.86,
      maxCellWidth: 220,
    );

    test('holds every tile', () {
      expect(grid.columns * grid.rows, greaterThanOrEqualTo(12));
    });

    test('keeps tile centres inside the stage', () {
      for (var i = 0; i < 12; i++) {
        final c = grid.centre(i);
        expect(c.x, inInclusiveRange(0, 800));
        expect(c.y, inInclusiveRange(0, 600));
      }
    });
  });

  group('nearestIndex', () {
    const points = [(x: 0.0, y: 0.0), (x: 100.0, y: 0.0), (x: 200.0, y: 0.0)];

    test('finds the closest point', () {
      expect(nearestIndex(points, 3, 90, 5), 1);
      expect(nearestIndex(points, 3, 400, 0), 2);
    });

    test('ignores points past count', () {
      expect(nearestIndex(points, 2, 400, 0), 1);
    });

    test('returns -1 for an empty list', () {
      expect(nearestIndex(points, 0, 0, 0), -1);
    });
  });
}
