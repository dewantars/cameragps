class AppConstants {
  AppConstants._();

  /// Minimum movement distance (in meters) before re-fetching Geocoding,
  /// Static Map, and OpenWeatherMap APIs.
  static const double minRefetchDistanceMeters = 50.0;

  /// Network timeout for weather and static map HTTP requests.
  static const Duration apiTimeout = Duration(seconds: 10);

  /// OpenWeatherMap Current Weather endpoint.
  static const String openWeatherBaseUrl =
      'https://api.openweathermap.org/data/2.5/weather';

  /// Google Maps Static API endpoint.
  static const String googleStaticMapBaseUrl =
      'https://maps.googleapis.com/maps/api/staticmap';

  /// Free map tile fallback endpoints (no billing / no API key required).
  static const String osmTileBaseUrl = 'https://tile.openstreetmap.org';
  static const String arcgisStreetTileBaseUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile';

  /// Descriptive User-Agent required by OpenStreetMap / Carto tile policies.
  static const String mapTileUserAgent = 'CameraGPS/1.0 (Flutter GPS Camera)';

  /// Default zoom level and pixel dimensions for the static mini map.
  static const int staticMapZoom = 16;
  static const String staticMapSize = '300x300';
  static const int staticMapScale = 2;

  /// Album name used by `gal` when saving burned-in photos to the gallery.
  static const String galleryAlbumName = 'GPS Camera';

  /// Locale for Indonesian date formatting (`EEE, dd/MM/yyyy, h:mm:ss a`).
  static const String dateLocale = 'id_ID';

  /// Pixel ratio for `RenderRepaintBoundary.toImage`.
  static const double capturePixelRatio = 3.0;

  /// Upper bound for logical width of the capture compositor so
  /// `360 * 3.0 = 1080px` yields crisp Full HD output with ~30% faster PNG
  /// encoding and lower memory usage.
  static const double maxCompositorLogicalWidth = 360.0;
}
