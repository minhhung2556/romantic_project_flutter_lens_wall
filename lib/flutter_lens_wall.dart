/// A wall of photos that fills its space, with a round lens that enlarges the
/// photos under the pointer.
library;

export 'src/lens_math.dart'
    show
        Lens,
        LensGrid,
        LensPlacement,
        applyLens,
        computeGrid,
        computeLens,
        lensTileWidth,
        nearestIndex,
        planLevels;
export 'src/lens_wall.dart';
export 'src/lens_wall_controller.dart';
