import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissionStatus {
  const AppPermissionStatus({
    required this.cameraGranted,
    required this.cameraPermanentlyDenied,
    required this.locationGranted,
    required this.locationPermanentlyDenied,
    required this.locationServiceEnabled,
  });

  final bool cameraGranted;
  final bool cameraPermanentlyDenied;
  final bool locationGranted;
  final bool locationPermanentlyDenied;
  final bool locationServiceEnabled;

  bool get allCoreGranted => cameraGranted && locationGranted;

  bool get anyPermanentlyDenied =>
      cameraPermanentlyDenied || locationPermanentlyDenied;
}

/// Manages runtime permissions:
/// - Camera & Location via `permission_handler`
/// - Gallery write access via `gal` (`Gal.hasAccess` / `Gal.requestAccess`)
///   for clean Android 13+ scoped-storage and iOS compatibility.
class PermissionService {
  Future<AppPermissionStatus> checkCorePermissions() async {
    final cameraStatus = await Permission.camera.status;
    final locationStatus = await Permission.locationWhenInUse.status;
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    return AppPermissionStatus(
      cameraGranted: cameraStatus.isGranted,
      cameraPermanentlyDenied: cameraStatus.isPermanentlyDenied,
      locationGranted: locationStatus.isGranted || locationStatus.isLimited,
      locationPermanentlyDenied: locationStatus.isPermanentlyDenied,
      locationServiceEnabled: serviceEnabled,
    );
  }

  Future<AppPermissionStatus> requestCorePermissions() async {
    final results = await <Permission>[
      Permission.camera,
      Permission.locationWhenInUse,
    ].request();

    final cameraStatus = results[Permission.camera] ?? PermissionStatus.denied;
    final locationStatus =
        results[Permission.locationWhenInUse] ?? PermissionStatus.denied;
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    return AppPermissionStatus(
      cameraGranted: cameraStatus.isGranted,
      cameraPermanentlyDenied: cameraStatus.isPermanentlyDenied,
      locationGranted: locationStatus.isGranted || locationStatus.isLimited,
      locationPermanentlyDenied: locationStatus.isPermanentlyDenied,
      locationServiceEnabled: serviceEnabled,
    );
  }

  bool _galleryAccessCached = false;

  /// Ensures gallery access using `gal` (`Gal.hasPermission` / `Gal.requestPermission`
  /// in gal v3) before saving burned-in photos. Caches positive results for the
  /// session to avoid redundant platform-channel round-trips on every capture.
  Future<bool> ensureGalleryAccess({bool forceRecheck = false}) async {
    if (_galleryAccessCached && !forceRecheck) return true;
    try {
      final hasAccess = await Gal.hasPermission(toAlbum: true);
      if (hasAccess) {
        _galleryAccessCached = true;
        return true;
      }
      final granted = await Gal.requestPermission(toAlbum: true);
      _galleryAccessCached = granted;
      return granted;
    } on GalException {
      _galleryAccessCached = false;
      return false;
    } catch (_) {
      return false;
    }
  }

  void invalidateGalleryAccessCache() {
    _galleryAccessCached = false;
  }

  Future<bool> openSettings() => openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
