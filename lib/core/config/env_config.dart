import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Safe accessor for environment variables loaded from `.env`.
/// Never throws when `.env` is missing, uninitialized, or contains empty keys.
class EnvConfig {
  EnvConfig._();

  static const String openWeatherKeyName = 'OPENWEATHER_API_KEY';
  static const String googleMapsStaticKeyName = 'GOOGLE_MAPS_STATIC_API_KEY';

  /// Loads `.env` gracefully without crashing the app if the file is absent
  /// or empty.
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Graceful fallback: keys remain empty and UI renders placeholders.
    }
  }

  static String get openWeatherApiKey => _getTrimmed(openWeatherKeyName);

  static String get googleMapsStaticApiKey =>
      _getTrimmed(googleMapsStaticKeyName);

  static bool get hasOpenWeatherApiKey => openWeatherApiKey.isNotEmpty;

  static bool get hasGoogleMapsStaticApiKey =>
      googleMapsStaticApiKey.isNotEmpty;

  static String _getTrimmed(String key) {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env[key] ?? '').trim();
  }
}
