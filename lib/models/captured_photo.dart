import 'watermark_data.dart';

/// Represents a burned-in photo saved to the gallery and cached locally for
/// immediate thumbnail display and in-app preview.
class CapturedPhoto {
  const CapturedPhoto({
    required this.filePath,
    required this.capturedAt,
    required this.watermarkData,
  });

  final String filePath;
  final DateTime capturedAt;
  final WatermarkData watermarkData;
}
