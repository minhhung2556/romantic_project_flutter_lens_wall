# Romantic Project - Flutter Lens Wall

A wall of photos with a round lens. The photos under the pointer grow and push their neighbours away, and each zoom out loads more photos into the same wall.

![Demo](./demo.gif)

## Features

- **Lens:** the tiles near a mouse pointer or a finger grow inside a round lens and push their neighbours away, so they never overlap. The largest tile is the focused one.
- **Zoom levels:** the first level shows a few large tiles. Each zoom out makes the tiles smaller and brings more photos into the same wall, until all of them are shown.
- **Lazy:** a photo is built only when its tile enters the wall for the first time, so images load on demand.
- **Many ways to zoom:** mouse wheel, a pinch with two fingers, the `-` and `+` keys, or a `LensWallController`. At the first and last level the wheel scrolls the page as usual.
- **Touch and keyboard:** a click opens a tile; with a finger the first tap enlarges a tile and a second tap opens it. Arrow keys move the lens and `Enter` opens the focused tile.
- **Motion aware:** follows [`flutter_motion_gate`](https://pub.dev/packages/flutter_motion_gate) and the system reduce-motion setting.
- **Any content:** build every tile yourself, or pass a list of `ImageProvider`s to `LensWall.images`.

## Usage samples

The [example](https://pub.dev/packages/flutter_lens_wall/example) shows a wall with a controller and zoom buttons. The samples below cover options that the example does not show.

**A wall of images**

```dart
LensWall.images(
  images: [
    for (final url in urls) NetworkImage(url),
  ],
  onOpen: (index) => openPhoto(index),
)
```

The wall fills the space it is given, so give it a height, for example with `SizedBox` or `Expanded`.

**Size the images for the lens**

A tile is laid out 150 logical pixels wide and can grow to `lensMaxSize` (260) in the middle of the lens, so decode it larger than it first appears.

```dart
LensWall(
  itemCount: urls.length,
  itemBuilder: (context, index) => Image.network(
    '${urls[index]}?w=400',
    fit: BoxFit.cover,
    gaplessPlayback: true,
  ),
)
```

**Zoom from code**

```dart
final controller = LensWallController();

LensWall(itemCount: 80, itemBuilder: build, controller: controller);

controller.zoomOut();            // more, smaller tiles
controller.zoomIn();             // fewer, larger tiles
controller.setLevel(2);
controller.state.shown;          // tiles shown at this level
controller.focusedIndex;         // -1 when no tile is in focus
```

## Customization

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `itemCount` | `int` | required | Number of photos in the wall. |
| `itemBuilder` | `IndexedWidgetBuilder` | required | Builds a tile. Called once, when the tile first enters the wall. |
| `onOpen` | `ValueChanged<int>?` | `null` | A tile is opened: mouse click, second tap with a finger, or `Enter`. |
| `onFocusChanged` | `ValueChanged<int>?` | `null` | The tile under the lens changes. `-1` means none. |
| `onLevelChanged` | `ValueChanged<LensWallLevel>?` | `null` | The zoom level or the number of shown tiles changes. |
| `controller` | `LensWallController?` | `null` | `zoomIn`, `zoomOut`, `setLevel`, `state` and `focusedIndex`. |
| `defaultLevel` | `int` | `0` | Zoom level on first layout. |
| `aspectRatio` | `double` | `1.5` | Tile width divided by tile height. |
| `levelFactors` | `List<double>` | `[1, 0.62, 0.4]` | Tile size of each level, as a fraction of the base size. One more level always shows every photo. |
| `minTileWidth` | `double` | `72` | Smallest base tile width. |
| `maxTileWidth` | `double` | `150` | Largest base tile width. |
| `lensRadius` | `double` | `0.25` | Radius of the lens, as a fraction of the shorter side of the wall. |
| `lensMaxSize` | `double` | `260` | Largest width of the tile in the middle of the lens. |
| `tileFill` | `double` | `0.86` | Part of a grid cell that a tile covers. |
| `padding` | `double` | `0.05` | Empty border around the matrix, as a fraction of the shorter side. |
| `wheelZoom` | `bool` | `true` | Lets the mouse wheel change the zoom level. |
| `tileColor` | `Color` | `0x29808080` | Colour behind a tile while it loads. |
| `focusShadow` | `List<BoxShadow>` | white ring and soft shadow | Shadow around the focused tile. |
| `autofocus` | `bool` | `false` | Takes keyboard focus when first built. |
| `semanticLabel` | `String?` | `null` | Accessible name of the wall. |

## Development environment

- Flutter 3.50.1 (Dart 3.14.0) on the stable channel.
- Requires Dart `^3.13.0` and Flutter `>=3.47.0`.
- Run `flutter analyze` and `flutter test` in the package folder, and run the example from `example/`.
