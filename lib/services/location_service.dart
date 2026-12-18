import 'dart:async';
import 'dart:ui';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../core/config/app_constants.dart';
import '../models/location_info.dart';

/// Handles GPS positioning, >50m movement filtering, and reverse geocoding.
class LocationService {
  /// Returns `true` when there is no previous fetched coordinate or when the
  /// device has moved strictly farther than [thresholdMeters] (default 50m).
  static bool shouldRefetchForDistance({
    required double? lastLat,
    required double? lastLng,
    required double newLat,
    required double newLng,
    double thresholdMeters = AppConstants.minRefetchDistanceMeters,
  }) {
    if (lastLat == null || lastLng == null) {
      return true;
    }
    final distanceMeters = Geolocator.distanceBetween(
      lastLat,
      lastLng,
      newLat,
      newLng,
    );
    return distanceMeters > thresholdMeters;
  }

  Future<bool> isLocationServiceEnabled() {
    return Geolocator.isLocationServiceEnabled();
  }

  /// Gets the current GPS position with a safe fallback to last known position.
  Future<Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return await Geolocator.getLastKnownPosition();
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: AppConstants.apiTimeout,
        ),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Streams location updates with OS-level distance filtering (50 meters).
  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: AppConstants.minRefetchDistanceMeters.round(),
      ),
    );
  }

  /// Reverse-geocodes [latitude] & [longitude] into structured Indonesian
  /// address components. Always returns a valid [LocationInfo] even when
  /// offline or reverse geocoding fails.
  Future<LocationInfo> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final geocoding = Geocoding(locale: const Locale('id', 'ID'));
      final placemarks = await geocoding
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(AppConstants.apiTimeout);

      if (placemarks.isEmpty) {
        return LocationInfo(latitude: latitude, longitude: longitude);
      }

      final place = placemarks.first;
      final streetValue = _firstNonEmpty(<String?>[
        place.street,
        place.thoroughfare,
        place.name,
      ]);

      return LocationInfo(
        latitude: latitude,
        longitude: longitude,
        street: streetValue,
        subLocality: _clean(place.subLocality),
        locality: _clean(place.locality),
        subAdministrativeArea: _clean(place.subAdministrativeArea),
        administrativeArea: _clean(place.administrativeArea),
      );
    } catch (_) {
      return LocationInfo(latitude: latitude, longitude: longitude);
    }
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final cleaned = _clean(value);
      if (cleaned != null) return cleaned;
    }
    return null;
  }
}
