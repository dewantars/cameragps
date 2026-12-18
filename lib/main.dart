import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/app_constants.dart';
import 'core/config/env_config.dart';
import 'screens/camera_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep camera UI in portrait orientation for consistent vertical watermark layout.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Load `.env` safely (never crashes if keys are empty or file is absent).
  await EnvConfig.load();

  // Initialize Indonesian locale data for `DateFormat(..., 'id_ID')`.
  await initializeDateFormatting(AppConstants.dateLocale);

  runApp(const CameraGpsApp());
}

class CameraGpsApp extends StatelessWidget {
  const CameraGpsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Camera GPS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFD600),
          brightness: Brightness.dark,
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: Color(0xFF1E293B),
          contentTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        useMaterial3: true,
      ),
      home: const CameraScreen(),
    );
  }
}
