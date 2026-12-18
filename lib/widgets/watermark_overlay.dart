import 'package:material_ui/material_ui.dart';

import '../models/watermark_data.dart';
import '../models/weather_info.dart';
import 'mini_map_box.dart';

/// Dark semi-transparent 2-column GPS Timestamp & Weather overlay.
///
/// Layout:
/// - Left: Rounded mini map box (Google Maps Static API or graceful fallback).
/// - Right: Large `HH:mm:ss` clock positioned ABOVE a vertical yellow accent
///   line that aligns strictly from the Indonesian date row down through the
///   address, coordinates, optional note, and weather row.
class WatermarkOverlay extends StatelessWidget {
  const WatermarkOverlay({
    super.key,
    required this.data,
    this.isLoadingLocation = false,
  });

  final WatermarkData data;
  final bool isLoadingLocation;

  static const Color _accentYellow = Color(0xFFFFD600);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xB30B0F17),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (data.showMiniMap) ...[
            MiniMapBox(
              mapImageBytes: data.mapImageBytes,
              pinNormalizedOffset: data.mapPinOffset,
              showOsmAttribution: data.mapNeedsOsmAttribution,
              statusMessage: isLoadingLocation
                  ? 'Memuat Peta...'
                  : (data.mapStatusMessage ?? 'Peta Offline'),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Large real-time clock placed directly ABOVE the yellow bar.
                Text(
                  data.formattedTime,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    height: 1.05,
                    fontFeatures: [FontFeature.tabularFigures()],
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                // Vertical yellow bar spans from Date row down to Weather row.
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 3,
                        decoration: BoxDecoration(
                          color: _accentYellow,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              data.formattedDate,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              data.displayAddress,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                height: 1.28,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              data.displayCoordinates,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (data.customNote != null &&
                                data.customNote!.trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                data.customNote!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _accentYellow,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (data.showWeather) ...[
                              const SizedBox(height: 5),
                              _WeatherRow(weather: data.weather),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherRow extends StatelessWidget {
  const _WeatherRow({required this.weather});

  final WeatherInfo weather;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _WeatherMetric(
          icon: _resolveWeatherIcon(weather),
          iconColor: const Color(0xFFFFD600),
          label: weather.formattedTemperature,
        ),
        _WeatherMetric(
          icon: Icons.air_rounded,
          iconColor: const Color(0xFF93C5FD),
          label: weather.formattedWindSpeed,
        ),
        _WeatherMetric(
          icon: Icons.water_drop_rounded,
          iconColor: const Color(0xFF38BDF8),
          label: weather.formattedHumidity,
        ),
      ],
    );
  }

  IconData _resolveWeatherIcon(WeatherInfo weather) {
    final main = (weather.conditionMain ?? '').toLowerCase();
    final iconCode = weather.iconCode ?? '';
    final isNight = iconCode.endsWith('n');

    if (main.contains('clear')) {
      return isNight ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded;
    }
    if (main.contains('thunderstorm')) {
      return Icons.thunderstorm_rounded;
    }
    if (main.contains('rain') || main.contains('drizzle')) {
      return Icons.grain_rounded;
    }
    if (main.contains('snow')) {
      return Icons.ac_unit_rounded;
    }
    if (main.contains('mist') ||
        main.contains('fog') ||
        main.contains('haze') ||
        main.contains('smoke')) {
      return Icons.foggy;
    }
    if (main.contains('cloud')) {
      return isNight ? Icons.nights_stay_outlined : Icons.cloud_rounded;
    }
    return Icons.wb_cloudy_outlined;
  }
}

class _WeatherMetric extends StatelessWidget {
  const _WeatherMetric({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: iconColor),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
