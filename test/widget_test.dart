import 'package:cameragps/models/location_info.dart';
import 'package:cameragps/models/watermark_data.dart';
import 'package:cameragps/models/weather_info.dart';
import 'package:cameragps/widgets/watermark_overlay.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('WatermarkOverlay renders graceful fallback without crashing',
      (WidgetTester tester) async {
    final data = WatermarkData(
      timestamp: DateTime(2026, 12, 16, 19, 38, 10),
      mapStatusMessage: 'API Key Kosong',
      weather: const WeatherInfo.fallback(statusNote: 'API Key Kosong'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatermarkOverlay(data: data),
        ),
      ),
    );

    expect(find.text('19:38:10'), findsOneWidget);
    expect(find.text('API Key Kosong'), findsOneWidget);
    expect(find.text('--°C'), findsOneWidget);
    expect(find.text('-- m/s'), findsOneWidget);
    expect(find.text('--%'), findsOneWidget);
    expect(find.text('Lat: --, Long: --'), findsOneWidget);
  });

  testWidgets('WatermarkOverlay formats 2-decimal weather and 4-decimal GPS',
      (WidgetTester tester) async {
    final data = WatermarkData(
      timestamp: DateTime(2026, 12, 16, 19, 38, 10),
      location: const LocationInfo(
        latitude: -6.224135,
        longitude: 106.809712,
        street: 'Jl. Jend. Sudirman',
        subLocality: 'Senayan',
        locality: 'Kebayoran Baru',
        subAdministrativeArea: 'Jakarta Selatan',
        administrativeArea: 'DKI Jakarta',
      ),
      weather: const WeatherInfo(
        temperatureCelsius: 29.4,
        windSpeedMs: 3.2,
        humidityPercent: 74,
        conditionMain: 'Clouds',
        iconCode: '03n',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatermarkOverlay(data: data),
        ),
      ),
    );

    expect(find.text('19:38:10'), findsOneWidget);
    expect(
      find.text(
        'Jl. Jend. Sudirman, Senayan, Kebayoran Baru, Jakarta Selatan, DKI Jakarta',
      ),
      findsOneWidget,
    );
    expect(find.text('Lat: -6.2241°, Long: 106.8097°'), findsOneWidget);
    expect(find.text('29.40°C'), findsOneWidget);
    expect(find.text('3.20 m/s'), findsOneWidget);
    expect(find.text('74%'), findsOneWidget);
  });
}
