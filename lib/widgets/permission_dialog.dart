import 'package:material_ui/material_ui.dart';

/// Shows an actionable dialog when camera, location, or gallery permissions
/// are denied or permanently denied, guiding the user to app settings.
class PermissionDialog {
  PermissionDialog._();

  static Future<void> show({
    required BuildContext context,
    required String title,
    required String message,
    required bool isPermanentlyDenied,
    required Future<void> Function() onOpenSettings,
    Future<void> Function()? onRetry,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151C28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.privacy_tip_rounded,
                color: Color(0xFFFFD600),
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 14,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Tutup',
                style: TextStyle(color: Colors.white60),
              ),
            ),
            if (!isPermanentlyDenied && onRetry != null)
              TextButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await onRetry();
                },
                child: const Text(
                  'Coba Lagi',
                  style: TextStyle(color: Color(0xFFFFD600)),
                ),
              ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFD600),
                foregroundColor: const Color(0xFF0B0F17),
              ),
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await onOpenSettings();
              },
              child: const Text(
                'Buka Pengaturan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }
}
