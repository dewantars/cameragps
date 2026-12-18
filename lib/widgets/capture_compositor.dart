import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/config/app_constants.dart';
import '../models/watermark_data.dart';
import 'watermark_overlay.dart';

/// Paints the captured photo together with the upright [WatermarkOverlay]
/// inside a [RepaintBoundary] so [RenderRepaintBoundary.toImage] can burn the
/// watermark into the saved image reliably and quickly.
///
/// Design invariants:
/// 1. NEVER hidden with `Visibility(visible: false)` or `Offstage(offstage: true)`:
///    must remain actively painted (positioned behind the opaque camera UI layer).
/// 2. Logical width is capped to [AppConstants.maxCompositorLogicalWidth] (`360px`)
///    so `pixelRatio: 3.0` yields crisp `1080px` Full HD without OOM or slow PNG encoding.
/// 3. Uses a pre-downscaled [ImageProvider] (`ResizeImage`) so multi-megapixel
///    camera JPEGs are never decoded at 12-50MP unnecessarily.
/// 4. Watermark is rendered outside any camera mirror transform so front-camera
///    captures never flip or mirror watermark text/maps.
class CaptureCompositor extends StatelessWidget {
  const CaptureCompositor({
    super.key,
    required this.boundaryKey,
    required this.photoImageProvider,
    required this.watermarkData,
    required this.photoAspectRatio,
    required this.maxLogicalWidth,
  });

  final GlobalKey boundaryKey;
  final ImageProvider photoImageProvider;
  final WatermarkData watermarkData;

  /// Width / height ratio of the captured photo (e.g. `3 / 4` or `9 / 16`).
  final double photoAspectRatio;

  /// Available viewport logical width (clamped to [AppConstants.maxCompositorLogicalWidth]).
  final double maxLogicalWidth;

  static double computeLogicalWidth(double maxLogicalWidth) {
    return math.min(
      math.max(maxLogicalWidth, 320.0),
      AppConstants.maxCompositorLogicalWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeAspectRatio = photoAspectRatio.clamp(0.45, 1.5);
    final logicalWidth = computeLogicalWidth(maxLogicalWidth);
    final logicalHeight = (logicalWidth / safeAspectRatio).clamp(
      logicalWidth * 0.75,
      logicalWidth * 2.0,
    );

    return IgnorePointer(
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: boundaryKey,
          child: SizedBox(
            width: logicalWidth,
            height: logicalHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Pre-downscaled captured photo (upright EXIF orientation).
                Image(
                  image: photoImageProvider,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
                // Upright watermark overlay (never mirrored even for front camera).
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 14,
                  child: WatermarkOverlay(data: watermarkData),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
