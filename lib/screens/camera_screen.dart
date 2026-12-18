import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../core/config/app_constants.dart';
import '../models/captured_photo.dart';
import '../models/location_info.dart';
import '../models/watermark_data.dart';
import '../models/weather_info.dart';
import '../services/capture_service.dart';
import '../services/location_service.dart';
import '../services/permission_service.dart';
import '../services/static_map_service.dart';
import '../services/weather_service.dart';
import '../widgets/camera_bottom_bar.dart';
import '../widgets/camera_top_bar.dart';
import '../widgets/capture_compositor.dart';
import '../widgets/countdown_overlay.dart';
import '../widgets/permission_dialog.dart';
import '../widgets/watermark_overlay.dart';
import 'photo_preview_screen.dart';

class _PendingCapture {
  const _PendingCapture({
    required this.photoImageProvider,
    required this.watermarkData,
    required this.aspectRatio,
  });

  final ImageProvider photoImageProvider;
  final WatermarkData watermarkData;
  final double aspectRatio;
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  final PermissionService _permissionService = PermissionService();
  final LocationService _locationService = LocationService();
  final WeatherService _weatherService = WeatherService();
  final StaticMapService _staticMapService = StaticMapService();
  late final CaptureService _captureService;

  final GlobalKey _compositorBoundaryKey = GlobalKey();

  // Camera state
  List<CameraDescription> _cameras = const [];
  CameraController? _cameraController;
  int _selectedCameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;
  int _timerSeconds = 0; // 0 (Off), 3, 5
  int _countdownRemaining = 0;
  bool _isInitializingCamera = true;
  bool _isCameraInitInFlight = false;
  bool _isRequestingPermissions = false;
  bool _isCapturing = false;
  bool _showShutterFlash = false;
  int _pendingSaveCount = 0;
  bool _cameraPermissionGranted = false;
  bool _cameraPermissionPermanentlyDenied = false;
  bool _locationPermissionGranted = false;
  String? _cameraError;

  // Watermark & Smart Fetching state
  WatermarkData _watermarkData = WatermarkData(timestamp: DateTime.now());
  double? _lastFetchedLat;
  double? _lastFetchedLng;
  bool _isFetchingEnvironment = false;
  Timer? _clockTimer;
  StreamSubscription<Position>? _positionSubscription;

  // Compositor & last saved photo state
  _PendingCapture? _pendingCapture;
  CapturedPhoto? _lastCapturedPhoto;

  @override
  void initState() {
    super.initState();
    _captureService = CaptureService(permissionService: _permissionService);
    WidgetsBinding.instance.addObserver(this);
    _startClockTimer();
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopClockTimer();
    _stopLocationStream();
    _cameraController?.dispose();
    _weatherService.dispose();
    _staticMapService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Ignore transient lifecycle events caused by Android's permission popup
    // so CameraX is never initialized twice concurrently.
    if (_isRequestingPermissions) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stopClockTimer();
      _stopLocationStream();
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed) {
      _startClockTimer();
      _resumeResources();
    }
  }

  Future<void> _bootstrap() async {
    _isRequestingPermissions = true;
    late final AppPermissionStatus status;
    try {
      status = await _permissionService.requestCorePermissions();
    } finally {
      _isRequestingPermissions = false;
    }
    if (!mounted) return;

    setState(() {
      _cameraPermissionGranted = status.cameraGranted;
      _cameraPermissionPermanentlyDenied = status.cameraPermanentlyDenied;
      _locationPermissionGranted = status.locationGranted;
    });

    if (!status.cameraGranted) {
      setState(() => _isInitializingCamera = false);
      await _showPermissionPrompt(
        title: 'Izin Kamera Diperlukan',
        message:
            'Aplikasi membutuhkan akses kamera untuk menampilkan live preview dan mengambil foto.',
        isPermanentlyDenied: status.cameraPermanentlyDenied,
      );
    } else {
      await _initCamera(cameraIndex: _selectedCameraIndex);
    }

    if (status.locationGranted) {
      await _startLocationTracking(triggerInitialFetch: true);
    } else {
      if (mounted) {
        setState(() {
          _watermarkData = _watermarkData.copyWith(
            mapStatusMessage: 'Izin Lokasi Ditolak',
            weather: const WeatherInfo.fallback(statusNote: 'Izin Lokasi'),
          );
        });
      }
      if (status.cameraGranted) {
        await _showPermissionPrompt(
          title: 'Izin Lokasi Diperlukan',
          message:
              'Aktifkan izin lokasi agar aplikasi dapat menampilkan koordinat GPS, alamat lengkap, peta mini, dan data cuaca.',
          isPermanentlyDenied: status.locationPermanentlyDenied,
        );
      }
    }
  }

  Future<void> _resumeResources() async {
    final status = await _permissionService.checkCorePermissions();
    if (!mounted) return;

    setState(() {
      _cameraPermissionGranted = status.cameraGranted;
      _cameraPermissionPermanentlyDenied = status.cameraPermanentlyDenied;
      _locationPermissionGranted = status.locationGranted;
    });

    if (status.cameraGranted &&
        _cameraController == null &&
        !_isCameraInitInFlight) {
      await _initCamera(cameraIndex: _selectedCameraIndex);
    }

    if (status.locationGranted && _positionSubscription == null) {
      await _startLocationTracking(
        triggerInitialFetch: _lastFetchedLat == null,
      );
    }
  }

  void _startClockTimer() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _watermarkData = _watermarkData.copyWith(timestamp: DateTime.now());
      });
    });
  }

  void _stopClockTimer() {
    _clockTimer?.cancel();
    _clockTimer = null;
  }

  Future<void> _releaseCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    if (mounted) {
      setState(() {});
    }
    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  Future<void> _initCamera({required int cameraIndex}) async {
    if (_isCameraInitInFlight) return;
    _isCameraInitInFlight = true;

    if (mounted) {
      setState(() {
        _isInitializingCamera = true;
        _cameraError = null;
      });
    }

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _isInitializingCamera = false;
            _cameraError = 'Tidak ada kamera yang terdeteksi pada perangkat.';
          });
        }
        return;
      }

      final safeIndex = cameraIndex % _cameras.length;
      final selectedCamera = _cameras[safeIndex];

      final previousController = _cameraController;
      _cameraController = null;
      if (previousController != null) {
        await previousController.dispose();
        // Give CameraX a short moment to complete unbindAll() on Android devices.
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }

      CameraController? initializedController;
      CameraException? lastCameraException;

      // Try high resolution first; fall back to medium for Camera2 LIMITED devices.
      for (final preset in const [
        ResolutionPreset.high,
        ResolutionPreset.medium,
      ]) {
        final candidate = CameraController(
          selectedCamera,
          preset,
          enableAudio: false,
        );
        try {
          await candidate.initialize();
          initializedController = candidate;
          break;
        } on CameraException catch (e) {
          lastCameraException = e;
          await candidate.dispose();
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }

      if (initializedController == null) {
        throw lastCameraException ??
            CameraException('init_failed', 'Gagal menginisialisasi kamera.');
      }

      await _applyFlashModeSafely(initializedController, _flashMode);

      if (!mounted) {
        await initializedController.dispose();
        return;
      }

      setState(() {
        _selectedCameraIndex = safeIndex;
        _cameraController = initializedController;
        _isInitializingCamera = false;
      });
    } on CameraException catch (e) {
      if (mounted) {
        final rawDesc = e.description ?? 'Gagal menginisialisasi kamera.';
        final conciseDesc = rawDesc.length > 180
            ? '${rawDesc.substring(0, 180)}...'
            : rawDesc;
        setState(() {
          _isInitializingCamera = false;
          _cameraError = conciseDesc;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isInitializingCamera = false;
          _cameraError = 'Terjadi kesalahan saat membuka kamera.';
        });
      }
    } finally {
      _isCameraInitInFlight = false;
    }
  }

  Future<void> _applyFlashModeSafely(
    CameraController controller,
    FlashMode mode,
  ) async {
    try {
      await controller.setFlashMode(mode);
    } catch (_) {
      // Front cameras or certain devices may not support every flash mode.
    }
  }

  Future<void> _startLocationTracking({
    required bool triggerInitialFetch,
  }) async {
    _stopLocationStream();

    if (triggerInitialFetch) {
      await _refreshLocationAndWeather(force: true);
    }

    try {
      _positionSubscription = _locationService.getPositionStream().listen(
        (Position position) {
          final shouldFetch = LocationService.shouldRefetchForDistance(
            lastLat: _lastFetchedLat,
            lastLng: _lastFetchedLng,
            newLat: position.latitude,
            newLng: position.longitude,
          );
          if (shouldFetch) {
            _fetchEnvironmentData(
              latitude: position.latitude,
              longitude: position.longitude,
            );
          }
        },
        onError: (_) {
          // Stream errors handled gracefully without crashing.
        },
      );
    } catch (_) {
      // Ignore stream startup error if GPS service is temporarily disabled.
    }
  }

  void _stopLocationStream() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  Future<void> _refreshLocationAndWeather({bool force = false}) async {
    if (_isFetchingEnvironment) return;

    if (!_locationPermissionGranted) {
      final status = await _permissionService.requestCorePermissions();
      if (!mounted) return;
      setState(() {
        _locationPermissionGranted = status.locationGranted;
      });
      if (!status.locationGranted) {
        await _showPermissionPrompt(
          title: 'Izin Lokasi Diperlukan',
          message:
              'Berikan izin lokasi untuk memperbarui koordinat, alamat, peta mini, dan cuaca.',
          isPermanentlyDenied: status.locationPermanentlyDenied,
        );
        return;
      }
    }

    final serviceEnabled = await _locationService.isLocationServiceEnabled();
    if (!serviceEnabled && mounted) {
      _showSnackBar('Layanan GPS mati. Aktifkan GPS untuk lokasi akurat.');
    }

    if (mounted) {
      setState(() => _isFetchingEnvironment = true);
    }

    final position = await _locationService.getCurrentPosition();
    if (!mounted) return;

    if (position == null) {
      setState(() {
        _isFetchingEnvironment = false;
        _watermarkData = _watermarkData.copyWith(
          mapStatusMessage: 'GPS Tidak Tersedia',
          weather: const WeatherInfo.fallback(statusNote: 'GPS Offline'),
        );
      });
      return;
    }

    final shouldFetch = force ||
        LocationService.shouldRefetchForDistance(
          lastLat: _lastFetchedLat,
          lastLng: _lastFetchedLng,
          newLat: position.latitude,
          newLng: position.longitude,
        );

    if (!shouldFetch) {
      setState(() => _isFetchingEnvironment = false);
      return;
    }

    await _fetchEnvironmentData(
      latitude: position.latitude,
      longitude: position.longitude,
      alreadyMarkedFetching: true,
    );
  }

  Future<void> _fetchEnvironmentData({
    required double latitude,
    required double longitude,
    bool alreadyMarkedFetching = false,
  }) async {
    if (_isFetchingEnvironment && !alreadyMarkedFetching) return;

    if (mounted) {
      final currentLoc = _watermarkData.location;
      setState(() {
        _isFetchingEnvironment = true;
        _watermarkData = _watermarkData.copyWith(
          location: currentLoc != null
              ? currentLoc.copyWith(latitude: latitude, longitude: longitude)
              : LocationInfo(latitude: latitude, longitude: longitude),
        );
      });
    }

    try {
      final results = await Future.wait<Object>([
        _locationService.reverseGeocode(
          latitude: latitude,
          longitude: longitude,
        ),
        _weatherService.fetchCurrentWeather(
          latitude: latitude,
          longitude: longitude,
        ),
        _staticMapService.fetchMiniMap(
          latitude: latitude,
          longitude: longitude,
        ),
      ]);

      final locationInfo = results[0] as LocationInfo;
      final weatherInfo = results[1] as WeatherInfo;
      final mapResult = results[2] as StaticMapResult;

      if (!mounted) return;

      _lastFetchedLat = latitude;
      _lastFetchedLng = longitude;

      setState(() {
        _isFetchingEnvironment = false;
        _watermarkData = _watermarkData.copyWith(
          location: locationInfo,
          weather: weatherInfo,
          mapImageBytes: mapResult.bytes,
          clearMapImage: !mapResult.hasImage,
          mapPinOffset: mapResult.pinNormalizedOffset,
          clearMapPinOffset: mapResult.pinNormalizedOffset == null,
          mapNeedsOsmAttribution: mapResult.isOsmAttributionRequired,
          mapStatusMessage: mapResult.statusMessage,
          clearMapStatusMessage: mapResult.hasImage,
        );
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isFetchingEnvironment = false);
      }
    }
  }

  Future<void> _handleCapturePressed() async {
    final controller = _cameraController;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing ||
        _pendingSaveCount >= 3 ||
        controller.value.isTakingPicture) {
      return;
    }

    setState(() => _isCapturing = true);
    File? rawPhotoFile;
    ui.Image? capturedBoundaryImage;

    try {
      // Optional countdown timer (3s / 5s)
      if (_timerSeconds > 0) {
        for (int remaining = _timerSeconds; remaining > 0; remaining--) {
          if (!mounted) return;
          setState(() => _countdownRemaining = remaining);
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (!mounted) return;
        setState(() => _countdownRemaining = 0);
      }

      // Freeze watermark timestamp at exact shutter moment.
      final frozenWatermark = _watermarkData.copyWith(
        timestamp: DateTime.now(),
      );

      final XFile capturedXFile = await controller.takePicture();
      rawPhotoFile = File(capturedXFile.path);
      if (!mounted) return;

      // Instant tactile shutter flash feedback.
      _triggerShutterFlash();

      // Single-pass downscaled decode matching the exact compositor pixel width
      // (~1080px Full HD at pixelRatio 3.0) so we never decode 12-50MP twice.
      final logicalWidth = CaptureCompositor.computeLogicalWidth(
        MediaQuery.sizeOf(context).width,
      );
      final targetDecodeWidth =
          (logicalWidth * AppConstants.capturePixelRatio).round();
      final ImageProvider downscaledProvider = ResizeImage(
        FileImage(rawPhotoFile),
        width: targetDecodeWidth,
      );
      final double aspectRatio =
          await _decodeAndResolveAspectRatio(downscaledProvider);
      if (!mounted) return;

      setState(() {
        _pendingCapture = _PendingCapture(
          photoImageProvider: downscaledProvider,
          watermarkData: frozenWatermark,
          aspectRatio: aspectRatio,
        );
      });

      // Wait 1 frame so CaptureCompositor paints with already-decoded image & map bytes.
      await WidgetsBinding.instance.endOfFrame;

      // Fast GPU snapshot of the painted RepaintBoundary.
      capturedBoundaryImage = await _captureService.captureBoundaryImage(
        _compositorBoundaryKey,
        pixelRatio: AppConstants.capturePixelRatio,
      );

      // Immediately release compositor & unlock shutter so camera feels snappy,
      // while PNG encoding & gallery saving run asynchronously in background.
      final ui.Image imageToSave = capturedBoundaryImage;
      capturedBoundaryImage = null;
      final File fileToDelete = rawPhotoFile;
      rawPhotoFile = null;

      if (mounted) {
        setState(() {
          _pendingCapture = null;
          _isCapturing = false;
          _pendingSaveCount += 1;
        });
      }

      unawaited(
        _encodeAndSaveInBackground(
          image: imageToSave,
          watermarkData: frozenWatermark,
          rawPhotoFile: fileToDelete,
        ),
      );
    } catch (e) {
      capturedBoundaryImage?.dispose();
      if (rawPhotoFile != null && rawPhotoFile.existsSync()) {
        unawaited(rawPhotoFile.delete().catchError((_) => rawPhotoFile!));
      }
      if (!mounted) return;
      setState(() {
        _pendingCapture = null;
        _countdownRemaining = 0;
        _isCapturing = false;
      });
      _showSnackBar('Gagal memotret: $e');
    }
  }

  void _triggerShutterFlash() {
    if (!mounted) return;
    setState(() => _showShutterFlash = true);
    Future<void>.delayed(const Duration(milliseconds: 110), () {
      if (mounted) {
        setState(() => _showShutterFlash = false);
      }
    });
  }

  Future<void> _encodeAndSaveInBackground({
    required ui.Image image,
    required WatermarkData watermarkData,
    required File rawPhotoFile,
  }) async {
    try {
      final savedPhoto = await _captureService.encodeAndSaveImage(
        image: image,
        watermarkData: watermarkData,
      );

      if (mounted) {
        setState(() {
          _lastCapturedPhoto = savedPhoto;
          _pendingSaveCount = (_pendingSaveCount - 1).clamp(0, 99);
        });
        _showSnackBar(
          'Foto tersimpan ke Galeri (${AppConstants.galleryAlbumName})',
        );
      }
    } on GalleryPermissionException {
      if (mounted) {
        setState(() {
          _pendingSaveCount = (_pendingSaveCount - 1).clamp(0, 99);
        });
        await _showPermissionPrompt(
          title: 'Izin Galeri Diperlukan',
          message:
              'Aplikasi membutuhkan izin penyimpanan galeri agar foto dengan watermark dapat disimpan.',
          isPermanentlyDenied: true,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _pendingSaveCount = (_pendingSaveCount - 1).clamp(0, 99);
        });
        _showSnackBar('Gagal menyimpan foto: $e');
      }
    } finally {
      if (rawPhotoFile.existsSync()) {
        try {
          await rawPhotoFile.delete();
        } catch (_) {}
      }
    }
  }

  /// Decodes the downscaled image once into Flutter's image cache and returns
  /// its aspect ratio (`width / height`) in a single pass.
  Future<double> _decodeAndResolveAspectRatio(ImageProvider provider) {
    final completer = Completer<double>();
    final stream = provider.resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        info.dispose();
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete(h > 0 ? (w / h) : (3 / 4));
        }
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete(3 / 4);
        }
      },
    );
    stream.addListener(listener);
    return completer.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        stream.removeListener(listener);
        return 3 / 4;
      },
    );
  }

  void _cycleFlashMode() {
    final nextMode = switch (_flashMode) {
      FlashMode.auto => FlashMode.always,
      FlashMode.always => FlashMode.off,
      _ => FlashMode.auto,
    };
    setState(() => _flashMode = nextMode);
    final controller = _cameraController;
    if (controller != null && controller.value.isInitialized) {
      _applyFlashModeSafely(controller, nextMode);
    }
  }

  void _cycleTimerMode() {
    final nextTimer = switch (_timerSeconds) {
      0 => 3,
      3 => 5,
      _ => 0,
    };
    setState(() => _timerSeconds = nextTimer);
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isCapturing) return;
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _initCamera(cameraIndex: nextIndex);
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      SystemNavigator.pop();
    }
  }

  void _openLastPhotoPreview() {
    final photo = _lastCapturedPhoto;
    if (photo == null) {
      _showSnackBar('Belum ada foto yang diambil.');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoPreviewScreen(photo: photo),
      ),
    );
  }

  Future<void> _openEditOverlaySheet() async {
    final noteController = TextEditingController(
      text: _watermarkData.customNote ?? '',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121926),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Pengaturan Watermark & Preview',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFFFD600),
                    title: const Text(
                      'Tampilkan Peta Mini',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    value: _watermarkData.showMiniMap,
                    onChanged: (value) {
                      setState(() {
                        _watermarkData =
                            _watermarkData.copyWith(showMiniMap: value);
                      });
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFFFFD600),
                    title: const Text(
                      'Tampilkan Data Cuaca',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    value: _watermarkData.showWeather,
                    onChanged: (value) {
                      setState(() {
                        _watermarkData =
                            _watermarkData.copyWith(showWeather: value);
                      });
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteController,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Catatan Tambahan (Opsional)',
                      labelStyle: const TextStyle(color: Colors.white60),
                      hintText: 'Contoh: Inspeksi Lapangan Blok A',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: const Color(0xFF1C2536),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _watermarkData = _watermarkData.copyWith(
                          customNote: value,
                          clearCustomNote: value.trim().isEmpty,
                        );
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                          ),
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _refreshLocationAndWeather(force: true);
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Refresh GPS'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFFD600),
                            foregroundColor: const Color(0xFF0B0F17),
                          ),
                          onPressed: _lastCapturedPhoto == null
                              ? null
                              : () {
                                  Navigator.of(sheetContext).pop();
                                  _openLastPhotoPreview();
                                },
                          icon: const Icon(Icons.photo_outlined, size: 18),
                          label: const Text(
                            'Preview Foto',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    noteController.dispose();
  }

  Future<void> _showPermissionPrompt({
    required String title,
    required String message,
    required bool isPermanentlyDenied,
  }) async {
    if (!mounted) return;
    await PermissionDialog.show(
      context: context,
      title: title,
      message: message,
      isPermanentlyDenied: isPermanentlyDenied,
      onOpenSettings: () async {
        await _permissionService.openSettings();
      },
      onRetry: isPermanentlyDenied ? null : _bootstrap,
    );
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFFFFD600),
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final pendingCapture = _pendingCapture;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Actively painted off-camera RepaintBoundary compositor (NEVER hidden
          // with Visibility(visible: false) so RenderRepaintBoundary always paints).
          if (pendingCapture != null)
            CaptureCompositor(
              boundaryKey: _compositorBoundaryKey,
              photoImageProvider: pendingCapture.photoImageProvider,
              watermarkData: pendingCapture.watermarkData,
              photoAspectRatio: pendingCapture.aspectRatio,
              maxLogicalWidth: screenWidth,
            ),

          // Main opaque camera experience covering the compositor completely.
          ColoredBox(
            color: Colors.black,
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildCameraViewport(),

                      // Top controls
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: CameraTopBar(
                          flashMode: _flashMode,
                          timerSeconds: _timerSeconds,
                          canSwitchCamera: _cameras.length > 1,
                          isRefreshingData: _isFetchingEnvironment,
                          isBusy: _isCapturing,
                          onBack: _handleBack,
                          onCycleFlash: _cycleFlashMode,
                          onCycleTimer: _cycleTimerMode,
                          onRefreshData: () =>
                              _refreshLocationAndWeather(force: true),
                          onSwitchCamera: _switchCamera,
                        ),
                      ),

                      // Real-time watermark overlay at bottom of camera preview
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: WatermarkOverlay(
                          data: _watermarkData,
                          isLoadingLocation: _isFetchingEnvironment &&
                              _watermarkData.mapImageBytes == null,
                        ),
                      ),

                      // Countdown indicator when timer 3s / 5s is active
                      if (_countdownRemaining > 0)
                        CountdownOverlay(
                          secondsRemaining: _countdownRemaining,
                        ),

                      // Instant tactile shutter flash feedback
                      IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _showShutterFlash ? 0.55 : 0.0,
                          duration: const Duration(milliseconds: 90),
                          child: const ColoredBox(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),

                // Bottom controls
                CameraBottomBar(
                  lastPhoto: _lastCapturedPhoto,
                  isCapturing: _isCapturing,
                  isSavingInBackground: _pendingSaveCount > 0,
                  isCameraReady: _cameraController != null &&
                      _cameraController!.value.isInitialized &&
                      _pendingSaveCount < 3,
                  onCapture: _handleCapturePressed,
                  onOpenLastPhoto: _openLastPhotoPreview,
                  onOpenEditSheet: _openEditOverlaySheet,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraViewport() {
    if (!_cameraPermissionGranted) {
      return _buildPermissionFallback();
    }

    if (_isInitializingCamera) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFFFFD600)),
            SizedBox(height: 12),
            Text(
              'Menyiapkan Kamera...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final controller = _cameraController;
    if (_cameraError != null ||
        controller == null ||
        !controller.value.isInitialized) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 84, 28, 170),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                color: Colors.white54,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                _cameraError ?? 'Kamera belum siap.',
                textAlign: TextAlign.center,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD600),
                  foregroundColor: const Color(0xFF0B0F17),
                ),
                onPressed: () => _initCamera(cameraIndex: _selectedCameraIndex),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final previewSize = controller.value.previewSize;
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final double previewWidth = previewSize != null
        ? (isPortrait ? previewSize.height : previewSize.width)
        : 9.0;
    final double previewHeight = previewSize != null
        ? (isPortrait ? previewSize.width : previewSize.height)
        : 16.0;

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewWidth,
          height: previewHeight,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildPermissionFallback() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              color: Color(0xFFFFD600),
              size: 54,
            ),
            const SizedBox(height: 14),
            const Text(
              'Akses Kamera Diperlukan',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Izinkan akses kamera dan lokasi untuk menggunakan GPS Timestamp & Weather Camera.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                if (!_cameraPermissionPermanentlyDenied)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white30),
                    ),
                    onPressed: _bootstrap,
                    child: const Text('Minta Izin'),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD600),
                    foregroundColor: const Color(0xFF0B0F17),
                  ),
                  onPressed: () => _permissionService.openSettings(),
                  child: const Text(
                    'Buka Pengaturan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
