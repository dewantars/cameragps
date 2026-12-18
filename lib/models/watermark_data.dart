import 'dart:typed_data';
import 'dart:ui';

import 'package:intl/intl.dart';

import '../core/config/app_constants.dart';
import 'location_info.dart';
import 'weather_info.dart';

/// Immutable snapshot of all data rendered inside the camera watermark overlay.
class WatermarkData {
  const WatermarkData({
    required this.timestamp,
    this.location,
    this.weather = const WeatherInfo.fallback(),
    this.mapImageBytes,
    this.mapPinOffset,
    this.mapNeedsOsmAttribution = false,
    this.mapStatusMessage,
    this.customNote,
    this.showMiniMap = true,
    this.showWeather = true,
  });

  final DateTime timestamp;
  final LocationInfo? location;
  final WeatherInfo weather;
  final Uint8List? mapImageBytes;
  final Offset? mapPinOffset;
  final bool mapNeedsOsmAttribution;
  final String? mapStatusMessage;
  final String? customNote;
  final bool showMiniMap;
  final bool showWeather;

  /// Real-time clock (`HH:mm:ss`).
  String get formattedTime => DateFormat('HH:mm:ss').format(timestamp);

  /// Indonesian localized date & time (`EEE, dd/MM/yyyy, h:mm:ss a`, `id_ID`).
  String get formattedDate {
    try {
      return DateFormat(
        'EEE, dd/MM/yyyy, h:mm:ss a',
        AppConstants.dateLocale,
      ).format(timestamp);
    } catch (_) {
      return DateFormat('EEE, dd/MM/yyyy, h:mm:ss a').format(timestamp);
    }
  }

  String get displayAddress =>
      location?.formattedAddress ?? 'Mencari alamat lokasi...';

  String get displayCoordinates =>
      location?.formattedCoordinates ?? 'Lat: --, Long: --';

  WatermarkData copyWith({
    DateTime? timestamp,
    LocationInfo? location,
    bool clearLocation = false,
    WeatherInfo? weather,
    Uint8List? mapImageBytes,
    bool clearMapImage = false,
    Offset? mapPinOffset,
    bool clearMapPinOffset = false,
    bool? mapNeedsOsmAttribution,
    String? mapStatusMessage,
    bool clearMapStatusMessage = false,
    String? customNote,
    bool clearCustomNote = false,
    bool? showMiniMap,
    bool? showWeather,
  }) {
    return WatermarkData(
      timestamp: timestamp ?? this.timestamp,
      location: clearLocation ? null : (location ?? this.location),
      weather: weather ?? this.weather,
      mapImageBytes:
          clearMapImage ? null : (mapImageBytes ?? this.mapImageBytes),
      mapPinOffset:
          clearMapPinOffset ? null : (mapPinOffset ?? this.mapPinOffset),
      mapNeedsOsmAttribution:
          mapNeedsOsmAttribution ?? this.mapNeedsOsmAttribution,
      mapStatusMessage: clearMapStatusMessage
          ? null
          : (mapStatusMessage ?? this.mapStatusMessage),
      customNote: clearCustomNote ? null : (customNote ?? this.customNote),
      showMiniMap: showMiniMap ?? this.showMiniMap,
      showWeather: showWeather ?? this.showWeather,
    );
  }
}
