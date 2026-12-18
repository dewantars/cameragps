import 'dart:convert';
import 'dart:typed_data';

import 'package:cameragps/core/config/env_config.dart';
import 'package:cameragps/models/weather_info.dart';
import 'package:cameragps/services/static_map_service.dart';
import 'package:cameragps/services/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('EnvConfig & Graceful Fallback', () {
    test('EnvConfig safely returns empty strings when dotenv not initialized',
        () {
      expect(EnvConfig.openWeatherApiKey, isEmpty);
      expect(EnvConfig.googleMapsStaticApiKey, isEmpty);
      expect(EnvConfig.hasOpenWeatherApiKey, isFalse);
      expect(EnvConfig.hasGoogleMapsStaticApiKey, isFalse);
    });

    test('WeatherService returns fallback without HTTP call when key is empty',
        () async {
      var httpCalled = false;
      final client = MockClient((request) async {
        httpCalled = true;
        return http.Response('{}', 200);
      });

      final service = WeatherService(client: client, apiKeyOverride: '');
      final result = await service.fetchCurrentWeather(
        latitude: -6.2,
        longitude: 106.8,
      );

      expect(httpCalled, isFalse);
      expect(result.isFallback, isTrue);
      expect(result.formattedTemperature, '--°C');
      expect(result.formattedWindSpeed, '-- m/s');
      expect(result.formattedHumidity, '--%');
    });

    test('WeatherService parses 2-decimal temperature and wind speed',
        () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['units'], 'metric');
        return http.Response(
          jsonEncode({
            'main': {'temp': 30.156, 'humidity': 68},
            'wind': {'speed': 4.5},
            'weather': [
              {'main': 'Clear', 'description': 'cerah', 'icon': '01d'}
            ],
          }),
          200,
        );
      });

      final service =
          WeatherService(client: client, apiKeyOverride: 'test_key');
      final result = await service.fetchCurrentWeather(
        latitude: -6.2,
        longitude: 106.8,
      );

      expect(result.isFallback, isFalse);
      expect(result.formattedTemperature, '30.16°C');
      expect(result.formattedWindSpeed, '4.50 m/s');
      expect(result.formattedHumidity, '68%');
    });

    test('WeatherService returns fallback on network error', () async {
      final client = MockClient((request) async {
        throw Exception('No internet');
      });

      final service =
          WeatherService(client: client, apiKeyOverride: 'test_key');
      final result = await service.fetchCurrentWeather(
        latitude: -6.2,
        longitude: 106.8,
      );

      expect(result, isA<WeatherInfo>());
      expect(result.isFallback, isTrue);
      expect(result.formattedTemperature, '--°C');
    });

    test('StaticMapService converts lat/lng to valid slippy-map tile & offset',
        () {
      // Jakarta Monas (~ -6.1754, 106.8272) at zoom 16
      final tile = StaticMapService.latLngToTile(
        latitude: -6.1754,
        longitude: 106.8272,
        zoom: 16,
      );

      expect(tile.zoom, 16);
      expect(tile.tileX, 52215);
      expect(tile.tileY, 33894);
      expect(tile.normalizedOffset.dx, inInclusiveRange(0.0, 1.0));
      expect(tile.normalizedOffset.dy, inInclusiveRange(0.0, 1.0));
    });

    test(
        'StaticMapService falls back to free OpenStreetMap tile when Google key is empty',
        () async {
      final fakePng = Uint8List.fromList([137, 80, 78, 71]);
      final requestedHosts = <String>[];
      final client = MockClient((request) async {
        requestedHosts.add(request.url.host);
        expect(request.headers['User-Agent'], isNotEmpty);
        return http.Response.bytes(
          fakePng,
          200,
          headers: {'content-type': 'image/png'},
        );
      });

      final service = StaticMapService(client: client, apiKeyOverride: '');
      final result = await service.fetchMiniMap(
        latitude: -6.1754,
        longitude: 106.8272,
      );

      expect(requestedHosts, ['tile.openstreetmap.org']);
      expect(result.hasImage, isTrue);
      expect(result.bytes, fakePng);
      expect(result.pinNormalizedOffset, isNotNull);
      expect(result.isOsmAttributionRequired, isTrue);
    });

    test('StaticMapService falls back to ArcGIS tile when OSM fails', () async {
      final fakeJpg = Uint8List.fromList([255, 216, 255, 224]);
      final requestedHosts = <String>[];
      final client = MockClient((request) async {
        requestedHosts.add(request.url.host);
        if (request.url.host == 'tile.openstreetmap.org') {
          return http.Response('Service Unavailable', 503);
        }
        return http.Response.bytes(
          fakeJpg,
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      });

      final service = StaticMapService(client: client, apiKeyOverride: '');
      final result = await service.fetchMiniMap(
        latitude: -6.1754,
        longitude: 106.8272,
      );

      expect(
        requestedHosts,
        ['tile.openstreetmap.org', 'server.arcgisonline.com'],
      );
      expect(result.hasImage, isTrue);
      expect(result.pinNormalizedOffset, isNotNull);
      expect(result.isOsmAttributionRequired, isFalse);
    });

    test('StaticMapService returns Peta Offline gracefully when offline',
        () async {
      final client = MockClient((request) async {
        throw Exception('No network');
      });

      final service = StaticMapService(client: client, apiKeyOverride: '');
      final result = await service.fetchMiniMap(
        latitude: -6.1754,
        longitude: 106.8272,
      );

      expect(result.hasImage, isFalse);
      expect(result.statusMessage, 'Peta Offline');
    });

    test('StaticMapService prefers Google Static Maps when key is provided',
        () async {
      final fakePng = Uint8List.fromList([137, 80, 78, 71]);
      final client = MockClient((request) async {
        expect(request.url.host, 'maps.googleapis.com');
        expect(request.url.queryParameters['markers'], 'color:red|-6.2,106.8');
        return http.Response.bytes(
          fakePng,
          200,
          headers: {'content-type': 'image/png'},
        );
      });

      final service =
          StaticMapService(client: client, apiKeyOverride: 'test_map_key');
      final result = await service.fetchMiniMap(
        latitude: -6.2,
        longitude: 106.8,
      );

      expect(result.hasImage, isTrue);
      expect(result.bytes, fakePng);
      expect(result.pinNormalizedOffset, isNull);
      expect(result.isOsmAttributionRequired, isFalse);
    });
  });
}
