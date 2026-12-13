import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_motion_gate/flutter_motion_gate.dart';

import 'lens_math.dart';
import 'lens_wall_controller.dart';

const List<BoxShadow> _defaultFocusShadow = <BoxShadow>[
  BoxShadow(color: Color(0xD9FFFFFF), spreadRadius: 1),
  BoxShadow(color: Color(0x99000000), blurRadius: 14, offset: Offset(0, 4)),
];

/// A wall of photos that fills the space it is given.
///
/// The first level shows as many large tiles as fit. Zooming out (mouse wheel,
/// a pinch with two fingers, the minus key, or [LensWallController.zoomOut])
/// makes the tiles smaller and loads more items into the same wall, until the
/// last level shows all of them. An item is built only when its tile enters
/// the wall for the first time.
///
/// The tiles near a mouse pointer or a finger grow inside a round lens and
/// push their neighbours away, so they never stack. The largest tile is the
/// focused one. A click opens it; on a touch screen the first tap enlarges a
/// tile and a second tap opens it.
///
/// The arrow keys move the lens, `Enter` opens the focused tile and `-` and
/// `+` zoom. The wall follows `flutter_motion_gate` and the system
/// reduce-motion setting: when animations are not allowed it moves at once.
class LensWall extends StatefulWidget {
  /// Creates a wall of [itemCount] tiles made by [itemBuilder].
  const LensWall({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.onOpen,
    this.onFocusChanged,
    this.onLevelChanged,
    this.controller,
    this.defaultLevel = 0,
    this.aspectRatio = 1.5,
    this.levelFactors = const <double>[1, 0.62, 0.4],
    this.minTileWidth = 72,
    this.maxTileWidth = 150,
    this.lensRadius = 0.25,
    this.lensMaxSize = 260,
    this.tileFill = 0.86,
    this.padding = 0.05,
    this.wheelZoom = true,
    this.tileColor = const Color(0x29808080),
    this.focusShadow = _defaultFocusShadow,
    this.autofocus = false,
    this.semanticLabel,
  }) : assert(itemCount >= 0),
       assert(aspectRatio > 0),
       assert(lensRadius > 0),
       assert(tileFill > 0 && tileFill <= 1);

  /// Creates a wall from a list of [images].
  LensWall.images({
    Key? key,
    required List<ImageProvider> images,
    ValueChanged<int>? onOpen,
    ValueChanged<int>? onFocusChanged,
    ValueChanged<LensWallLevel>? onLevelChanged,
    LensWallController? controller,
    int defaultLevel = 0,
    double aspectRatio = 1.5,
    List<double> levelFactors = const <double>[1, 0.62, 0.4],
    double minTileWidth = 72,
    double maxTileWidth = 150,
    double lensRadius = 0.25,
    double lensMaxSize = 260,
    double tileFill = 0.86,
    double padding = 0.05,
    bool wheelZoom = true,
    Color tileColor = const Color(0x29808080),
    List<BoxShadow> focusShadow = _defaultFocusShadow,
    bool autofocus = false,
    String? semanticLabel,
  }) : this(
         key: key,
         itemCount: images.length,
         itemBuilder: (context, index) => Image(
           image: images[index],
           fit: BoxFit.cover,
           gaplessPlayback: true,
           excludeFromSemantics: true,
         ),
         onOpen: onOpen,
         onFocusChanged: onFocusChanged,
         onLevelChanged: onLevelChanged,
         controller: controller,
         defaultLevel: defaultLevel,
         aspectRatio: aspectRatio,
         levelFactors: levelFactors,
         minTileWidth: minTileWidth,
         maxTileWidth: maxTileWidth,
         lensRadius: lensRadius,
         lensMaxSize: lensMaxSize,
         tileFill: tileFill,
         padding: padding,
         wheelZoom: wheelZoom,
         tileColor: tileColor,
         focusShadow: focusShadow,
         autofocus: autofocus,
         semanticLabel: semanticLabel,
       );

  /// Number of items in the wall, in the order they enter it.
  final int itemCount;

  /// Builds the content of a tile. It is called once, when the tile enters the
  /// wall for the first time, and its result is kept until [itemCount]
  /// changes, so it should depend only on the index. The content is laid out
  /// at [lensTileWidth] wide and then scaled, so it should fill the space it
  /// is given and be decoded larger than the resting tile.
  final IndexedWidgetBuilder itemBuilder;

  /// Called with the index of a tile when it is opened: a click, a second tap
  /// on a touch screen, or `Enter`.
  final ValueChanged<int>? onOpen;

  /// Called with the index of the tile under the lens when it changes, or -1
  /// when there is none.
  final ValueChanged<int>? onFocusChanged;

  /// Called when the zoom level or the number of shown tiles changes.
  final ValueChanged<LensWallLevel>? onLevelChanged;

  /// Zooms the wall from code and reports its state.
  final LensWallController? controller;

  /// Zoom level on first layout. 0 shows the fewest, largest tiles.
  final int defaultLevel;

  /// Tile width divided by tile height.
  final double aspectRatio;

  /// Tile size of each zoom level, as a fraction of the base tile size. One
  /// more level always shows every item.
  final List<double> levelFactors;

  /// Smallest base tile width, in logical pixels.
  final double minTileWidth;

  /// Largest base tile width, in logical pixels.
  final double maxTileWidth;

  /// Radius of the lens, as a fraction of the shorter side of the wall.
  final double lensRadius;

  /// Largest width, in logical pixels, of the tile in the middle of the lens.
  final double lensMaxSize;

  /// Part of a grid cell that a tile covers. The rest is the gap between tiles.
  final double tileFill;

  /// Empty border around the matrix, as a fraction of the shorter side of the
  /// wall.
  final double padding;

  /// Lets the mouse wheel change the zoom level while the pointer is over the
  /// wall. At either end the wheel scrolls the page as usual.
  final bool wheelZoom;

  /// Colour behind a tile while its content is loading.
  final Color tileColor;

  /// Shadow around the focused tile.
  final List<BoxShadow> focusShadow;

  /// Whether the wall takes keyboard focus when it is first built.
  final bool autofocus;

  /// Accessible name of the wall.
  final String? semanticLabel;

  @override
  State<LensWall> createState() => _LensWallState();
}

class _Tile {
  // Resting place and scale for the current zoom level.
  double tx = 0;
  double ty = 0;
  double ts = 1;
  // Where the tile is now, before the lens is applied.
  double x = 0;
  double y = 0;
  double s = 1;
  double alpha = 0;
  bool shown = false;
  // Where it is drawn, after the lens is applied.
  double px = 0;
  double py = 0;
  double ps = 1;
  Widget? content;
}

class _Down {
  _Down(this.position, this.kind, this.focused);
  final Offset position;
  final PointerDeviceKind kind;
  final int focused;
}

class _LensWallState extends State<LensWall>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final FocusNode _focusNode = FocusNode(debugLabel: 'LensWall');
  List<_Tile> _tiles = <_Tile>[];
  List<({double x, double y})> _rest = <({double x, double y})>[];
  List<int> _counts = <int>[0];
  LensGrid? _grid;
  Size _size = Size.zero;
  bool _needsLayout = true;
  bool _reduce = false;
  int _level = 0;
  int _loaded = 0;
  int _current = -1;
  double _lensX = 0;
  double _lensY = 0;
  double _aimX = 0;
  double _aimY = 0;
  double _power = 0;
  double _powerAim = 0;
  double _last = 0;
  double _wheelAt = -1;
  double _clock = 0;
  bool _hovered = false;
  LensWallLevel? _reported;
  final Map<int, Offset> _pointers = <int, Offset>{};
  double _pinchStart = 0;
  _Down? _down;

  @override
  void initState() {
    super.initState();
    _level = widget.defaultLevel;
    _ticker = createTicker(_onTick);
    widget.controller?.attach(_setLevel);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce =
        MediaQuery.maybeDisableAnimationsOf(context) == true ||
        !MotionGate.of(context);
  }

  @override
  void didUpdateWidget(LensWall oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach();
      widget.controller?.attach(_setLevel);
    }
    if (oldWidget.itemCount != widget.itemCount) {
      _tiles = <_Tile>[];
      _loaded = 0;
      _current = -1;
      _needsLayout = true;
    }
    if (oldWidget.aspectRatio != widget.aspectRatio ||
        !_sameFactors(oldWidget.levelFactors, widget.levelFactors) ||
        oldWidget.minTileWidth != widget.minTileWidth ||
        oldWidget.maxTileWidth != widget.maxTileWidth ||
        oldWidget.tileFill != widget.tileFill ||
        oldWidget.padding != widget.padding) {
      _needsLayout = true;
    }
  }

  bool _sameFactors(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    widget.controller?.detach();
    super.dispose();
  }

  int get _total => widget.itemCount;
  int get _shown => _counts[math.min(_level, _counts.length - 1)];

  void _afterFrame(VoidCallback callback) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback();
    });
  }

  void _kick() {
    if (_ticker.isActive) return;
    _last = 0;
    _ticker.start();
  }

  double _ease(double perFrame, double dt) =>
      1 - math.pow(1 - perFrame, dt * 60).toDouble();

  // Called while building: it does not call setState.
  void _layout({required bool animate}) {
    _needsLayout = false;
    final w = _size.width;
    final h = _size.height;
    if (_tiles.length != _total) {
      _tiles = List<_Tile>.generate(_total, (_) => _Tile());
      _rest = List<({double x, double y})>.filled(_total, (x: 0, y: 0));
    }
    if (w <= 0 || h <= 0 || _total == 0) {
      _grid = null;
      return;
    }
    final pad = math.min(w, h) * widget.padding;
    _counts = planLevels(
      total: _total,
      width: w - pad * 2,
      height: h - pad * 2,
      aspectRatio: widget.aspectRatio,
      levelFactors: widget.levelFactors.where((f) => f > 0).toList(),
      minTileWidth: widget.minTileWidth,
      maxTileWidth: widget.maxTileWidth,
    );
    _level = _level.clamp(0, _counts.length - 1);
    final n = _shown;
    final grid = computeGrid(
      count: n,
      stageWidth: w,
      stageHeight: h,
      aspectRatio: widget.aspectRatio,
      padding: widget.padding,
      tileFill: widget.tileFill,
      maxCellWidth: 220,
    );
    _grid = grid;
    for (var i = 0; i < _total; i++) {
      final t = _tiles[i];
      final show = i < n;
      final c = grid.centre(i);
      t.tx = c.x;
      t.ty = c.y;
      t.ts = grid.scale;
      _rest[i] = (x: c.x, y: c.y);
      if (show && !t.shown) {
        t.x = t.tx;
        t.y = t.ty;
        t.s = animate ? grid.scale * 0.2 : grid.scale;
        if (!animate) t.alpha = 1;
      }
      if (!animate) {
        t.x = t.tx;
        t.y = t.ty;
        t.s = t.ts;
        t.alpha = show ? 1 : 0;
      }
      t.shown = show;
    }
    _loaded = math.max(_loaded, n);
    if (_current >= n) {
      _current = -1;
      _afterFrame(() => _reportFocus(-1));
    }
    final state = LensWallLevel(
      level: _level,
      levelCount: _counts.length,
      shown: n,
      total: _total,
    );
    if (state != _reported) {
      _reported = state;
      _afterFrame(() {
        widget.controller?.updateState(state);
        widget.onLevelChanged?.call(state);
      });
    }
    _kick();
  }

  void _reportFocus(int index) {
    widget.controller?.updateFocus(index);
    widget.onFocusChanged?.call(index);
  }

  void _setFocus(int index) {
    if (index == _current) return;
    _current = index;
    _reportFocus(index);
  }

  bool _setLevel(int next) {
    if (_counts.isEmpty || _grid == null) return false;
    final target = next.clamp(0, _counts.length - 1);
    if (target == _level) return false;
    _level = target;
    _layout(animate: true);
    if (mounted) setState(() {});
    return true;
  }

  void _onTick(Duration elapsed) {
    _clock = elapsed.inMicroseconds / 1e6;
    final dt = math.min(0.05, _clock - _last);
    _last = _clock;
    final busy = _step(dt);
    if (mounted) setState(() {});
    if (!busy) _ticker.stop();
  }

  /// Advances the wall by [dt] seconds. Returns whether it is still moving.
  bool _step(double dt) {
    final grid = _grid;
    if (grid == null) return false;
    final lens = computeLens(
      stageWidth: _size.width,
      stageHeight: _size.height,
      cellWidth: grid.cellWidth,
      tileFill: widget.tileFill,
      lensRadius: widget.lensRadius,
      lensMaxSize: widget.lensMaxSize,
    );
    final lensEase = _reduce ? 1.0 : _ease(0.22, dt);
    _lensX += (_aimX - _lensX) * lensEase;
    _lensY += (_aimY - _lensY) * lensEase;
    _power += (_powerAim - _power) * (_reduce ? 1.0 : _ease(0.12, dt));
    final ease = _reduce ? 1.0 : _ease(0.16, dt);
    final fade = _reduce ? 1.0 : _ease(0.1, dt);
    var moving = false;
    for (final t in _tiles) {
      final target = t.shown ? 1.0 : 0.0;
      if ((target - t.alpha).abs() > 0.01) {
        t.alpha += (target - t.alpha) * fade;
        moving = true;
      } else {
        t.alpha = target;
      }
      if (!t.shown && t.alpha <= 0) continue;
      t.x += (t.tx - t.x) * ease;
      t.y += (t.ty - t.y) * ease;
      t.s += (t.ts - t.s) * ease;
      if ((t.tx - t.x).abs() + (t.ty - t.y).abs() > 0.3 ||
          (t.ts - t.s).abs() > 0.002) {
        moving = true;
      }
      final p = applyLens(
        LensPlacement(t.x, t.y, t.s),
        _lensX,
        _lensY,
        lens,
        _power,
      );
      t.px = p.x;
      t.py = p.y;
      t.ps = p.s;
    }
    if (_power > 0.5) _setFocus(nearestIndex(_rest, _shown, _lensX, _lensY));
    return moving ||
        (_aimX - _lensX).abs() + (_aimY - _lensY).abs() > 0.3 ||
        (_powerAim - _power).abs() > 0.004;
  }

  void _aim(Offset local) {
    _aimX = local.dx;
    _aimY = local.dy;
    if (_power < 0.05) {
      _lensX = _aimX;
      _lensY = _aimY;
    }
    _powerAim = 1;
    _kick();
  }

  void _open(int index) {
    if (index >= 0 && index < _total) widget.onOpen?.call(index);
  }

  double _pinchDistance() {
    if (_pointers.length < 2) return 0;
    final points = _pointers.values.toList();
    return (points[0] - points[1]).distance;
  }

  void _onDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) {
      _pinchStart = _pinchDistance();
      _down = null;
      return;
    }
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) {
      _down = null;
      return;
    }
    _down = _Down(e.localPosition, e.kind, _current);
    _aim(e.localPosition);
  }

  void _onMove(PointerMoveEvent e) {
    if (_pointers.containsKey(e.pointer)) {
      _pointers[e.pointer] = e.localPosition;
    }
    if (_pointers.length == 2 && _pinchStart > 0) {
      final ratio = _pinchDistance() / _pinchStart;
      if (ratio < 0.75 || ratio > 1.33) {
        _setLevel(_level + (ratio < 1 ? 1 : -1));
        _pinchStart = _pinchDistance();
      }
      return;
    }
    _aim(e.localPosition);
  }

  void _onHover(PointerHoverEvent e) {
    if (e.kind == PointerDeviceKind.mouse) {
      _hovered = true;
      _aim(e.localPosition);
    }
  }

  void _onUp(PointerUpEvent e) {
    final start = _down;
    _pointers.remove(e.pointer);
    if (_pointers.length < 2) _pinchStart = 0;
    _down = null;
    if (start == null) return;
    if ((e.localPosition - start.position).distance > 10) return;
    final hit = nearestIndex(
      _rest,
      _shown,
      e.localPosition.dx,
      e.localPosition.dy,
    );
    if (hit < 0) return;
    final touch = start.kind != PointerDeviceKind.mouse;
    // On touch the first tap enlarges a tile; a second tap on the same tile opens it.
    if (!touch || start.focused == hit) _open(hit);
  }

  void _onCancel(PointerCancelEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2) _pinchStart = 0;
    _down = null;
  }

  void _onSignal(PointerSignalEvent event) {
    if (!widget.wheelZoom || event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0) return;
    final step = dy > 0 ? 1 : -1;
    final next = _level + step;
    // At either end the page scrolls as usual.
    if (next < 0 || next >= _counts.length) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final now = event.timeStamp.inMicroseconds / 1e6;
      if (_wheelAt >= 0 && now - _wheelAt < 0.38) return;
      _wheelAt = now;
      _setLevel(next);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _grid == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_current < 0) return KeyEventResult.ignored;
      _open(_current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _setLevel(_level + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _setLevel(_level - 1);
      return KeyEventResult.handled;
    }
    final columns = _grid!.columns;
    final step = key == LogicalKeyboardKey.arrowLeft
        ? -1
        : key == LogicalKeyboardKey.arrowRight
        ? 1
        : key == LogicalKeyboardKey.arrowUp
        ? -columns
        : key == LogicalKeyboardKey.arrowDown
        ? columns
        : 0;
    if (step == 0) return KeyEventResult.ignored;
    // The first arrow key starts at the first tile; later ones move from the focused tile.
    final index = _current < 0 ? 0 : (_current + step).clamp(0, _shown - 1);
    final target = _tiles[index];
    _aimX = target.tx;
    _aimY = target.ty;
    _powerAim = 1;
    if (_power < 0.05) {
      _lensX = _aimX;
      _lensY = _aimY;
    }
    _kick();
    return KeyEventResult.handled;
  }

  void _onFocusChange(bool focused) {
    if (!focused && _pointers.isEmpty && !_hovered) {
      _powerAim = 0;
      _kick();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: _onKey,
        onFocusChange: _onFocusChange,
        child: MouseRegion(
          onExit: (_) {
            _hovered = false;
            _powerAim = 0;
            _kick();
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onDown,
            onPointerMove: _onMove,
            onPointerHover: _onHover,
            onPointerUp: _onUp,
            onPointerCancel: _onCancel,
            onPointerSignal: _onSignal,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(
                  constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
                  constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
                );
                if (size != _size) {
                  _size = size;
                  _layout(animate: false);
                } else if (_needsLayout) {
                  _layout(animate: false);
                }
                return ClipRect(
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: _buildTiles(context),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTiles(BuildContext context) {
    if (_grid == null) return const <Widget>[];
    final tileWidth = lensTileWidth;
    final tileHeight = lensTileWidth / widget.aspectRatio;
    final visible = <_Tile>[];
    final indexes = <_Tile, int>{};
    for (var i = 0; i < math.min(_loaded, _tiles.length); i++) {
      final t = _tiles[i];
      if (!t.shown && t.alpha <= 0.01) continue;
      visible.add(t);
      indexes[t] = i;
    }
    visible.sort((a, b) => (a.ps / a.ts).compareTo(b.ps / b.ts));
    return <Widget>[
      for (final t in visible)
        Positioned(
          key: ValueKey<int>(indexes[t]!),
          left: t.px - tileWidth / 2,
          top: t.py - tileHeight / 2,
          width: tileWidth,
          height: tileHeight,
          child: IgnorePointer(child: _tileWidget(context, t, indexes[t]!)),
        ),
    ];
  }

  Widget _tileWidget(BuildContext context, _Tile t, int index) {
    t.content ??= widget.itemBuilder(context, index);
    Widget child = Transform.scale(
      scale: t.ps,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.tileColor,
          boxShadow: index == _current ? widget.focusShadow : null,
        ),
        child: ClipRect(child: t.content),
      ),
    );
    if (t.alpha < 0.99) {
      child = Opacity(opacity: t.alpha.clamp(0.0, 1.0), child: child);
    }
    return child;
  }
}
