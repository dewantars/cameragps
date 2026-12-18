import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

import '../core/config/app_constants.dart';
import '../models/captured_photo.dart';
import '../models/watermark_data.dart';
import 'permission_service.dart';

class GalleryPermissionException implements Exception {
  const GalleryPermissionException([
    this.message = 'Izin penyimpanan galeri ditolak.',
  ]);

  final String message;

  @override
  String toString() => message;
}

class CaptureException implements Exception {
  const CaptureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Captures a painted `RepaintBoundary` at `pixelRatio: 3.0` and saves the
/// burned-in PNG to the device gallery via `gal`, plus a local cache file for
/// instant thumbnail display and preview.
///
/// Split into [captureBoundaryImage] (fast GPU readback so the camera UI can
/// unlock immediately) and [encodeAndSaveImage] (async PNG encoding + parallel
/// gallery & preview-cache writes).
class CaptureService {
  CaptureService({PermissionService? permissionService})
      : _permissionService = permissionService ?? PermissionService();

  final PermissionService _permissionService;

  /// Fast GPU snapshot of the painted `RepaintBoundary`.
  /// Caller is responsible for disposing the returned [ui.Image] (handled
  /// automatically when passed to [encodeAndSaveImage]).
  Future<ui.Image> captureBoundaryImage(
    GlobalKey boundaryKey, {
    double pixelRatio = AppConstants.capturePixelRatio,
  }) async {
    RenderRepaintBoundary? boundary;

    for (var attempt = 0; attempt < 3; attempt++) {
      final renderObject = boundaryKey.currentContext?.findRenderObject();
      if (renderObject is RenderRepaintBoundary) {
        boundary = renderObject;
        if (!boundary.debugNeedsPaint) {
          break;
        }
      }
      await WidgetsBinding.instance.endOfFrame;
    }

    if (boundary == null) {
      throw const CaptureException(
        'Kompositor watermark tidak siap saat memotret.',
      );
    }

    return boundary.toImage(pixelRatio: pixelRatio);
  }

  /// Encodes [image] to PNG bytes (disposing [image] in `finally`) and saves
  /// to the device gallery + local preview file in parallel.
  Future<CapturedPhoto> encodeAndSaveImage({
    required ui.Image image,
    required WatermarkData watermarkData,
  }) async {
    final Uint8List pngBytes;
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw const CaptureException('Gagal mengonversi foto ke PNG.');
      }
      pngBytes = byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }

    return saveBurnedInPhoto(
      pngBytes: pngBytes,
      watermarkData: watermarkData,
    );
  }

  Future<Uint8List> captureBoundaryToPng(
    GlobalKey boundaryKey, {
    double pixelRatio = AppConstants.capturePixelRatio,
  }) async {
    final ui.Image image = await captureBoundaryImage(
      boundaryKey,
      pixelRatio: pixelRatio,
    );
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw const CaptureException('Gagal mengonversi foto ke PNG.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<CapturedPhoto> saveBurnedInPhoto({
    required Uint8List pngBytes,
    required WatermarkData watermarkData,
  }) async {
    final hasAccess = await _permissionService.ensureGalleryAccess();
    if (!hasAccess) {
      throw const GalleryPermissionException();
    }

    final now = watermarkData.timestamp;
    final fileName = 'GPS_CAM_${now.millisecondsSinceEpoch}';
    final tempDir = await getTemporaryDirectory();
    final previewFile = File('${tempDir.path}/$fileName.png');

    try {
      // Save to device gallery and write local preview thumbnail in parallel.
      await Future.wait<void>([
        Gal.putImageBytes(
          pngBytes,
          album: AppConstants.galleryAlbumName,
          name: fileName,
        ),
        previewFile.writeAsBytes(pngBytes, flush: true),
      ]);
    } on GalException catch (e) {
      if (e.type == GalExceptionType.permissionDenied) {
        _permissionService.invalidateGalleryAccessCache();
        throw const GalleryPermissionException();
      }
      throw CaptureException('Gagal menyimpan ke galeri: ${e.type.message}');
    }

    return CapturedPhoto(
      filePath: previewFile.path,
      capturedAt: now,
      watermarkData: watermarkData,
    );
  }
}
