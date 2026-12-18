import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Rounded square mini map container displaying Google Maps Static API bytes
/// or free OpenStreetMap/Carto tile bytes (with a crisp red GPS pin overlay),
/// or a clean dark map-grid placeholder when offline.
class MiniMapBox extends StatelessWidget {
  const MiniMapBox({
    super.key,
    required this.mapImageBytes,
    this.pinNormalizedOffset,
    this.showOsmAttribution = false,
    this.statusMessage,
    this.size = 96,
  });

  final Uint8List? mapImageBytes;

  /// Exact `(0..1, 0..1)` position of the user's coordinate inside the square
  /// tile image. When non-null, a red pin icon is overlaid at this location.
  final Offset? pinNormalizedOffset;

  final bool showOsmAttribution;
  final String? statusMessage;
  final double size;

  static const double _pinIconSize = 26;

  @override
  Widget build(BuildContext context) {
    final hasImage = mapImageBytes != null && mapImageBytes!.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF1A2230),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: hasImage ? _buildMapImage() : _buildFallbackPlaceholder(),
      ),
    );
  }

  Widget _buildMapImage() {
    final pinOffset = pinNormalizedOffset;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          mapImageBytes!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _buildFallbackPlaceholder(),
        ),
        if (pinOffset != null) _buildRedPinMarker(pinOffset),
        if (showOsmAttribution)
          Positioned(
            right: 3,
            bottom: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '© OSM',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 7,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRedPinMarker(Offset normalized) {
    // Clamp slightly inside bounds so the pin stays clearly visible even near tile edges.
    final tipX = normalized.dx.clamp(0.14, 0.86) * size;
    final tipY = normalized.dy.clamp(0.28, 0.90) * size;

    return Positioned(
      left: tipX - (_pinIconSize / 2),
      top: tipY - _pinIconSize + 3,
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.location_on_rounded,
            color: Colors.white,
            size: _pinIconSize + 3,
          ),
          Icon(
            Icons.location_on_rounded,
            color: Color(0xFFEF4444),
            size: _pinIconSize,
            shadows: [
              Shadow(
                color: Colors.black54,
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackPlaceholder() {
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _MapGridPainter()),
        Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.location_on_rounded,
                color: Color(0xFFEF4444),
                size: 26,
              ),
              const SizedBox(height: 4),
              Text(
                statusMessage ?? 'Peta Default',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF16202C);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;

    const step = 16.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final roadPaint = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(0, size.height * 0.65),
      Offset(size.width, size.height * 0.35),
      roadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.3, 0),
      Offset(size.width * 0.55, size.height),
      roadPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
