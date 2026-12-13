import 'package:flutter/foundation.dart';

/// The zoom state of a `LensWall`.
@immutable
class LensWallLevel {
  /// Creates a zoom state.
  const LensWallLevel({
    required this.level,
    required this.levelCount,
    required this.shown,
    required this.total,
  });

  /// Current zoom level. 0 shows the fewest, largest tiles.
  final int level;

  /// Number of zoom levels for the current size of the wall.
  final int levelCount;

  /// Number of tiles the current level shows.
  final int shown;

  /// Number of items in the wall.
  final int total;

  @override
  bool operator ==(Object other) =>
      other is LensWallLevel &&
      other.level == level &&
      other.levelCount == levelCount &&
      other.shown == shown &&
      other.total == total;

  @override
  int get hashCode => Object.hash(level, levelCount, shown, total);

  @override
  String toString() =>
      'LensWallLevel(level: $level, levelCount: $levelCount, shown: $shown, total: $total)';
}

/// Zooms a `LensWall` from code and tells its zoom level and focused tile.
///
/// Create it once, pass it to `LensWall.controller` and dispose it with the
/// widget that owns it.
class LensWallController extends ChangeNotifier {
  bool Function(int level)? _setLevel;
  LensWallLevel _state = const LensWallLevel(
    level: 0,
    levelCount: 0,
    shown: 0,
    total: 0,
  );
  int _focusedIndex = -1;

  /// Whether a wall is attached.
  bool get isAttached => _setLevel != null;

  /// The zoom state of the attached wall.
  LensWallLevel get state => _state;

  /// The index of the tile under the lens, or -1 when there is none.
  int get focusedIndex => _focusedIndex;

  /// Shows fewer, larger tiles. Returns false at the first level.
  bool zoomIn() => _setLevel?.call(_state.level - 1) ?? false;

  /// Shows more, smaller tiles. Returns false at the last level.
  bool zoomOut() => _setLevel?.call(_state.level + 1) ?? false;

  /// Jumps to a zoom level. Out of range values are clamped. Returns false
  /// when the level does not change.
  bool setLevel(int level) => _setLevel?.call(level) ?? false;

  /// Used by the wall to attach itself.
  void attach(bool Function(int level) setLevel) => _setLevel = setLevel;

  /// Used by the wall to detach itself.
  void detach() => _setLevel = null;

  /// Used by the wall to report its zoom state.
  void updateState(LensWallLevel state) {
    if (state == _state) return;
    _state = state;
    notifyListeners();
  }

  /// Used by the wall to report the focused tile.
  void updateFocus(int index) {
    if (index == _focusedIndex) return;
    _focusedIndex = index;
    notifyListeners();
  }
}
