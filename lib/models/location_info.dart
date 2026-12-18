/// Structured GPS coordinates and reverse-geocoded Indonesian address.
class LocationInfo {
  const LocationInfo({
    required this.latitude,
    required this.longitude,
    this.street,
    this.subLocality,
    this.locality,
    this.subAdministrativeArea,
    this.administrativeArea,
  });

  final double latitude;
  final double longitude;

  /// Jalan
  final String? street;

  /// Kelurahan / Desa
  final String? subLocality;

  /// Kecamatan
  final String? locality;

  /// Kabupaten / Kota
  final String? subAdministrativeArea;

  /// Provinsi
  final String? administrativeArea;

  /// Formats coordinates to 4 decimal places:
  /// `Lat: -6.2088°, Long: 106.8456°`
  String get formattedCoordinates =>
      'Lat: ${latitude.toStringAsFixed(4)}°, Long: ${longitude.toStringAsFixed(4)}°';

  /// Formats full address in Indonesian administrative order:
  /// Jalan, Kelurahan, Kecamatan, Kabupaten/Kota, Provinsi.
  /// Filters out empty and consecutive duplicate values cleanly.
  String get formattedAddress {
    final rawParts = <String?>[
      street,
      subLocality,
      locality,
      subAdministrativeArea,
      administrativeArea,
    ];

    final cleaned = <String>[];
    for (final part in rawParts) {
      final value = part?.trim() ?? '';
      if (value.isEmpty) continue;
      final normalizedValue = _normalizeAdminTerm(value);
      final alreadyIncluded = cleaned.any((existing) {
        final normalizedExisting = _normalizeAdminTerm(existing);
        return normalizedExisting == normalizedValue ||
            normalizedExisting.contains(normalizedValue);
      });
      if (!alreadyIncluded) {
        cleaned.add(value);
      }
    }

    if (cleaned.isEmpty) {
      return 'Alamat tidak tersedia';
    }
    return cleaned.join(', ');
  }

  static String _normalizeAdminTerm(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'\bkecamatan\b'), 'kec.')
        .replaceAll(RegExp(r'\bkabupaten\b'), 'kab.')
        .replaceAll(RegExp(r'\bkelurahan\b'), 'kel.')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  LocationInfo copyWith({
    double? latitude,
    double? longitude,
    String? street,
    String? subLocality,
    String? locality,
    String? subAdministrativeArea,
    String? administrativeArea,
  }) {
    return LocationInfo(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      street: street ?? this.street,
      subLocality: subLocality ?? this.subLocality,
      locality: locality ?? this.locality,
      subAdministrativeArea:
          subAdministrativeArea ?? this.subAdministrativeArea,
      administrativeArea: administrativeArea ?? this.administrativeArea,
    );
  }
}
