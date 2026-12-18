import 'package:cameragps/models/location_info.dart';
import 'package:cameragps/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Smart Fetching > 50m Rate-Limit Protection', () {
    test('returns true when no previous coordinates exist', () {
      expect(
        LocationService.shouldRefetchForDistance(
          lastLat: null,
          lastLng: null,
          newLat: -6.2000,
          newLng: 106.8000,
        ),
        isTrue,
      );
    });

    test('returns false when moved <= 50 meters (~22m)', () {
      // 0.0002 deg latitude is approximately 22.2 meters.
      expect(
        LocationService.shouldRefetchForDistance(
          lastLat: -6.2000,
          lastLng: 106.8000,
          newLat: -6.2002,
          newLng: 106.8000,
        ),
        isFalse,
      );
    });

    test('returns true when moved > 50 meters (~89m)', () {
      // 0.0008 deg latitude is approximately 88.9 meters.
      expect(
        LocationService.shouldRefetchForDistance(
          lastLat: -6.2000,
          lastLng: 106.8000,
          newLat: -6.2008,
          newLng: 106.8000,
        ),
        isTrue,
      );
    });
  });

  group('LocationInfo formatting', () {
    test('formats coordinates to 4 decimal places and deduplicates address', () {
      const info = LocationInfo(
        latitude: -6.175392,
        longitude: 106.827153,
        street: 'Jl. Medan Merdeka',
        subLocality: 'Gambir',
        locality: 'Gambir',
        subAdministrativeArea: 'Jakarta Pusat',
        administrativeArea: 'DKI Jakarta',
      );

      expect(info.formattedCoordinates, 'Lat: -6.1754°, Long: 106.8272°');
      expect(
        info.formattedAddress,
        'Jl. Medan Merdeka, Gambir, Jakarta Pusat, DKI Jakarta',
      );
    });

    test('skips redundant parts already contained in Android street string',
        () {
      const info = LocationInfo(
        latitude: -6.9679,
        longitude: 107.5554,
        street:
            'Blk. E7 No.7, Mekar Rahayu, Kec. Margaasih, Kabupaten Bandung, Jawa Barat 40218',
        subLocality: 'Mekar Rahayu',
        locality: 'Kec. Margaasih',
        subAdministrativeArea: 'Kabupaten Bandung',
        administrativeArea: 'Jawa Barat',
      );

      expect(
        info.formattedAddress,
        'Blk. E7 No.7, Mekar Rahayu, Kec. Margaasih, Kabupaten Bandung, Jawa Barat 40218',
      );
    });

    test('falls back cleanly when all address parts are empty', () {
      const info = LocationInfo(latitude: 0.0, longitude: 0.0);
      expect(info.formattedAddress, 'Alamat tidak tersedia');
    });
  });
}
