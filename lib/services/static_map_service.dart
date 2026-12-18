import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:http/http.dart' as http;

import '../core/config/app_constants.dart';
import '../core/config/env_config.dart';

/// Web Mercator slippy-map tile coordinate and normalized `(0..1, 0..1)`
/// position of the GPS point inside that tile.
class MapTilePoint {
  const MapTilePoint({
    required this.zoom,
    required this.tileX,
    required this.tileY,
    required this.normalizedOffset,
  });

  final int zoom;
  final int tileX;
  final int tileY;

  /// Exact fractional `(dx, dy)` in `[0.0, 1.0]` inside the tile image.
  final Offset normalizedOffset;
}

class StaticMapResult {
  const StaticMapResult({
    this.bytes,
    this.statusMessage,
    this.pinNormalizedOffset,
    this.isOsmAttributionRequired = false,
  });

  final Uint8List? bytes;
  final String? statusMessage;

  /// Non-null when using free OSM/Carto tiles (so [MiniMapBox] renders a crisp
  /// red pin at the exact coordinate). Null when Google Static Maps already
  /// baked the red pin into the image.
  final Offset? pinNormalizedOffset;

  final bool isOsmAttributionRequired;

  bool get hasImage => bytes != null && bytes!.isNotEmpty;
}

/// Fetches a mini map image as raw bytes so `RepaintBoundary` can paint it
/// synchronously during photo burn-in:
/// 1. Uses Google Maps Static API if `GOOGLE_MAPS_STATIC_API_KEY` is provided.
/// 2. Automatically falls back to 100% free Carto Voyager `@2x` / OpenStreetMap
///    tiles (no billing, no API key required) when the key is empty or fails.
/// 3. Falls back gracefully to a placeholder if completely offline.
class StaticMapService {
  StaticMapService({http.Client? client, this.apiKeyOverride})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final String? apiKeyOverride;

  /// Converts WGS84 `(latitude, longitude)` into slippy-map `(tileX, tileY)`
  /// plus the normalized sub-tile offset `(0..1, 0..1)`.
  static MapTilePoint latLngToTile({
    required double latitude,
    required double longitude,
    int zoom = AppConstants.staticMapZoom,
  }) {
    final clampedLat = latitude.clamp(-85.0511, 85.0511);
    final n = math.pow(2.0, zoom);
    final xExact = ((longitude + 180.0) / 360.0) * n;
    final latRad = clampedLat * math.pi / 180.0;
    final yExact =
        (1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n;

    final maxTileIndex = n.toInt() - 1;
    final tileX = xExact.floor().clamp(0, maxTileIndex);
    final tileY = yExact.floor().clamp(0, maxTileIndex);

    final fracX = (xExact - tileX).clamp(0.0, 1.0);
    final fracY = (yExact - tileY).clamp(0.0, 1.0);

    return MapTilePoint(
      zoom: zoom,
      tileX: tileX,
      tileY: tileY,
      normalizedOffset: Offset(fracX, fracY),
    );
  }

  Uri buildStaticMapUri({
    required double latitude,
    required double longitude,
    required String apiKey,
  }) {
    final coord = '$latitude,$longitude';
    return Uri.parse(AppConstants.googleStaticMapBaseUrl).replace(
      queryParameters: <String, String>{
        'center': coord,
        'zoom': '${AppConstants.staticMapZoom}',
        'size': AppConstants.staticMapSize,
        'scale': '${AppConstants.staticMapScale}',
        'maptype': 'roadmap',
        'markers': 'color:red|$coord',
        'key': apiKey,
      },
    );
  }

  Uri buildOsmTileUri(MapTilePoint tile) {
    return Uri.parse(
      '${AppConstants.osmTileBaseUrl}/'
      '${tile.zoom}/${tile.tileX}/${tile.tileY}.png',
    );
  }

  /// Esri / ArcGIS World Street Map uses `{z}/{y}/{x}` tile ordering.
  Uri buildArcGisTileUri(MapTilePoint tile) {
    return Uri.parse(
      '${AppConstants.arcgisStreetTileBaseUrl}/'
      '${tile.zoom}/${tile.tileY}/${tile.tileX}',
    );
  }

  Future<StaticMapResult> fetchMiniMap({
    required double latitude,
    required double longitude,
  }) async {
    final apiKey = (apiKeyOverride ?? EnvConfig.googleMapsStaticApiKey).trim();

    // 1. Prefer Google Maps Static API when user has configured a key.
    if (apiKey.isNotEmpty) {
      final googleBytes = await _downloadImageBytes(
        buildStaticMapUri(
          latitude: latitude,
          longitude: longitude,
          apiKey: apiKey,
        ),
      );
      if (googleBytes != null) {
        return StaticMapResult(bytes: googleBytes);
      }
    }

    // 2. Free fallback (no billing / no API key): OpenStreetMap -> ArcGIS World Street.
    final tile = latLngToTile(
      latitude: latitude,
      longitude: longitude,
      zoom: AppConstants.staticMapZoom,
    );

    final headers = const <String, String>{
      'User-Agent': AppConstants.mapTileUserAgent,
    };

    final osmBytes = await _downloadImageBytes(
      buildOsmTileUri(tile),
      headers: headers,
    );
    if (osmBytes != null) {
      return StaticMapResult(
        bytes: osmBytes,
        pinNormalizedOffset: tile.normalizedOffset,
        isOsmAttributionRequired: true,
      );
    }

    final arcGisBytes = await _downloadImageBytes(
      buildArcGisTileUri(tile),
      headers: headers,
    );
    if (arcGisBytes != null) {
      return StaticMapResult(
        bytes: arcGisBytes,
        pinNormalizedOffset: tile.normalizedOffset,
        isOsmAttributionRequired: false,
      );
    }

    return const StaticMapResult(statusMessage: 'Peta Offline');
  }

  Future<Uint8List?> _downloadImageBytes(
    Uri uri, {
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(AppConstants.apiTimeout);
      final contentType = response.headers['content-type'] ?? '';

      if (response.statusCode == 200 &&
          response.bodyBytes.isNotEmpty &&
          (contentType.isEmpty || contentType.startsWith('image/'))) {
        return response.bodyBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
