import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config/app_constants.dart';
import '../core/config/env_config.dart';
import '../models/weather_info.dart';

/// Fetches current weather from OpenWeatherMap (`units=metric`) with
/// graceful fallback when API key is empty or the device is offline.
class WeatherService {
  WeatherService({http.Client? client, this.apiKeyOverride})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  final String? apiKeyOverride;

  Future<WeatherInfo> fetchCurrentWeather({
    required double latitude,
    required double longitude,
  }) async {
    final apiKey = (apiKeyOverride ?? EnvConfig.openWeatherApiKey).trim();
    if (apiKey.isEmpty) {
      return const WeatherInfo.fallback(statusNote: 'API Key Kosong');
    }

    try {
      final uri = Uri.parse(AppConstants.openWeatherBaseUrl).replace(
        queryParameters: <String, String>{
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          'units': 'metric',
          'lang': 'id',
          'appid': apiKey,
        },
      );

      final response = await _client.get(uri).timeout(AppConstants.apiTimeout);
      if (response.statusCode != 200) {
        return const WeatherInfo.fallback(statusNote: 'Cuaca Tidak Tersedia');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const WeatherInfo.fallback(statusNote: 'Format Cuaca Invalid');
      }

      return WeatherInfo.fromOpenWeatherJson(decoded);
    } catch (_) {
      return const WeatherInfo.fallback(statusNote: 'Offline');
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
