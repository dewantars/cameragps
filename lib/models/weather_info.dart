/// Current weather snapshot from OpenWeatherMap (`units=metric`)
/// with graceful fallback formatting when offline or API key is empty.
class WeatherInfo {
  const WeatherInfo({
    this.temperatureCelsius,
    this.windSpeedMs,
    this.humidityPercent,
    this.conditionMain,
    this.conditionDescription,
    this.iconCode,
    this.isFallback = false,
    this.statusNote,
  });

  const WeatherInfo.fallback({this.statusNote})
      : temperatureCelsius = null,
        windSpeedMs = null,
        humidityPercent = null,
        conditionMain = null,
        conditionDescription = null,
        iconCode = null,
        isFallback = true;

  final double? temperatureCelsius;
  final double? windSpeedMs;
  final int? humidityPercent;
  final String? conditionMain;
  final String? conditionDescription;
  final String? iconCode;
  final bool isFallback;
  final String? statusNote;

  /// Temperature formatted with 2 decimal places (`xx.xx°C`) or `--°C`.
  String get formattedTemperature => temperatureCelsius != null
      ? '${temperatureCelsius!.toStringAsFixed(2)}°C'
      : '--°C';

  /// Wind speed formatted with 2 decimal places (`x.xx m/s`) or `-- m/s`.
  String get formattedWindSpeed => windSpeedMs != null
      ? '${windSpeedMs!.toStringAsFixed(2)} m/s'
      : '-- m/s';

  /// Humidity percentage (`xx%`) or `--%`.
  String get formattedHumidity =>
      humidityPercent != null ? '$humidityPercent%' : '--%';

  factory WeatherInfo.fromOpenWeatherJson(Map<String, dynamic> json) {
    final main = json['main'] as Map<String, dynamic>?;
    final wind = json['wind'] as Map<String, dynamic>?;
    final weatherList = json['weather'] as List<dynamic>?;
    final firstWeather = (weatherList != null && weatherList.isNotEmpty)
        ? weatherList.first as Map<String, dynamic>?
        : null;

    return WeatherInfo(
      temperatureCelsius: (main?['temp'] as num?)?.toDouble(),
      humidityPercent: (main?['humidity'] as num?)?.round(),
      windSpeedMs: (wind?['speed'] as num?)?.toDouble(),
      conditionMain: firstWeather?['main'] as String?,
      conditionDescription: firstWeather?['description'] as String?,
      iconCode: firstWeather?['icon'] as String?,
      isFallback: false,
    );
  }
}
