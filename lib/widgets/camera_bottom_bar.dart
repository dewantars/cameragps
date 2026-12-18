import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../models/captured_photo.dart';

/// Bottom camera bar:
/// - Left: Last captured photo thumbnail (opens preview)
/// - Center: Shutter button (handles capture + busy spinner)
/// - Right: Edit / Preview overlay button
class CameraBottomBar extends StatelessWidget {
  const CameraBottomBar({
    super.key,
    required this.lastPhoto,
    required this.isCapturing,
    this.isSavingInBackground = false,
    required this.isCameraReady,
    required this.onCapture,
    required this.onOpenLastPhoto,
    required this.onOpenEditSheet,
  });

  final CapturedPhoto? lastPhoto;
  final bool isCapturing;
  final bool isSavingInBackground;
  final bool isCameraReady;
  final VoidCallback onCapture;
  final VoidCallback onOpenLastPhoto;
  final VoidCallback onOpenEditSheet;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.only(
        top: 14,
        left: 24,
        right: 24,
        bottom: bottomInset + 16,
      ),
      color: const Color(0xE6080B10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _GalleryThumbnailButton(
            lastPhoto: lastPhoto,
            isSavingInBackground: isSavingInBackground,
            onTap: onOpenLastPhoto,
          ),
          _ShutterButton(
            isCapturing: isCapturing,
            isEnabled: isCameraReady && !isCapturing,
            onTap: onCapture,
          ),
          _EditPreviewButton(
            onTap: isCapturing ? null : onOpenEditSheet,
          ),
        ],
      ),
    );
  }
}

class _GalleryThumbnailButton extends StatelessWidget {
  const _GalleryThumbnailButton({
    required this.lastPhoto,
    required this.isSavingInBackground,
    required this.onTap,
  });

  final CapturedPhoto? lastPhoto;
  final bool isSavingInBackground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasFile = lastPhoto != null && File(lastPhoto!.filePath).existsSync();

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF1C2331),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasFile ? const Color(0xFFFFD600) : Colors.white24,
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasFile)
                  Image.file(
                    File(lastPhoto!.filePath),
                    fit: BoxFit.cover,
                    cacheWidth: 160,
                    gaplessPlayback: true,
                  )
                else
                  const Icon(
                    Icons.photo_library_outlined,
                    color: Colors.white60,
                    size: 24,
                  ),
                if (isSavingInBackground)
                  ColoredBox(
                    color: Colors.black.withValues(alpha: 0.45),
                    child: const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Color(0xFFFFD600),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isSavingInBackground ? 'Simpan...' : 'Galeri',
            style: TextStyle(
              color: isSavingInBackground
                  ? const Color(0xFFFFD600)
                  : Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    required this.isCapturing,
    required this.isEnabled,
    required this.onTap,
  });

  final bool isCapturing;
  final bool isEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isEnabled ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: isEnabled || isCapturing ? 1.0 : 0.45,
        child: Container(
          width: 74,
          height: 74,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: isCapturing
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Color(0xFF0B0F17),
                    ),
                  )
                : const Icon(
                    Icons.camera_alt_rounded,
                    color: Color(0xFF0B0F17),
                    size: 28,
                  ),
          ),
        ),
      ),
    );
  }
}

class _EditPreviewButton extends StatelessWidget {
  const _EditPreviewButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF1C2331),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24, width: 1.5),
            ),
            child: Icon(
              Icons.tune_rounded,
              color: onTap == null ? Colors.white38 : Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Edit',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
