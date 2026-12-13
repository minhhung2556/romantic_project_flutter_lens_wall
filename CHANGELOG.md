## [1.0.0] - 13/12/2026

* **New**:
  * `LensWall`: a wall of photos with a round lens. The tiles near the pointer grow and push their neighbours away, and the largest one is in focus.
  * Zoom levels: each zoom out makes the tiles smaller and loads more photos into the same wall, until all of them are shown.
  * `LensWall.images` builds a wall from a list of `ImageProvider`s.
  * `LensWallController` with `zoomIn`, `zoomOut`, `setLevel`, `state` and `focusedIndex`.
  * Mouse wheel, pinch with two fingers, and the `-` and `+` keys change the zoom level.
  * Click opens a tile; with a finger the first tap enlarges it and a second tap opens it.
  * Arrow keys move the lens and `Enter` opens the focused tile.
  * Photos are built only when their tile enters the wall for the first time.
  * Follows `flutter_motion_gate` and the system reduce-motion setting.
* **Example**:
  * An example app with a controller and zoom buttons.
