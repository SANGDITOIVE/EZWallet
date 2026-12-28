import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_fog_geometry.dart';

/// Compatibility shim keeping `FinaMapPixelLayer.filterByReplayDay` intact for
/// Stage 2 replay unit tests while actual rendering runs on MapLibre Native GPU
/// via [FinaMapFogGeometry].
class FinaMapPixelLayer {
  FinaMapPixelLayer._();

  static List<FinaMapPixelCell> filterByReplayDay(
    Iterable<FinaMapPixelCell> cells,
    int? maxReplayDay,
  ) {
    return FinaMapFogGeometry.filterByReplayDay(cells, maxReplayDay);
  }
}
