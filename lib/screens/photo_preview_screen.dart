import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/captured_photo.dart';

/// Full-screen viewer for the last burned-in photo along with its recorded
/// GPS & weather metadata.
class PhotoPreviewScreen extends StatelessWidget {
  const PhotoPreviewScreen({
    super.key,
    required this.photo,
  });

  final CapturedPhoto photo;

  @override
  Widget build(BuildContext context) {
    final file = File(photo.filePath);
    final data = photo.watermarkData;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0F17),
        foregroundColor: Colors.white,
        title: const Text(
          'Preview Foto',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: file.existsSync()
                  ? InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: Image.file(file, fit: BoxFit.contain),
                    )
                  : const Text(
                      'File foto tidak ditemukan.',
                      style: TextStyle(color: Colors.white70),
                    ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: MediaQuery.paddingOf(context).bottom + 14,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF111827),
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFFFFD600),
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Tersimpan di Galeri • ${data.formattedDate}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  data.displayAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${data.displayCoordinates}  •  '
                  '${data.weather.formattedTemperature}  •  '
                  '${data.weather.formattedWindSpeed}  •  '
                  '${data.weather.formattedHumidity}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 11,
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
