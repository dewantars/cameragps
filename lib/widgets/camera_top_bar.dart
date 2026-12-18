import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

/// Top camera control bar: Back, Flash (Auto/On/Off), Timer (Off/3s/5s),
/// manual GPS/Weather refresh, and Front/Back camera switch.
class CameraTopBar extends StatelessWidget {
  const CameraTopBar({
    super.key,
    required this.flashMode,
    required this.timerSeconds,
    required this.canSwitchCamera,
    required this.isRefreshingData,
    required this.isBusy,
    required this.onBack,
    required this.onCycleFlash,
    required this.onCycleTimer,
    required this.onRefreshData,
    required this.onSwitchCamera,
  });

  final FlashMode flashMode;
  final int timerSeconds;
  final bool canSwitchCamera;
  final bool isRefreshingData;
  final bool isBusy;
  final VoidCallback onBack;
  final VoidCallback onCycleFlash;
  final VoidCallback onCycleTimer;
  final VoidCallback onRefreshData;
  final VoidCallback onSwitchCamera;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 8,
        left: 12,
        right: 12,
        bottom: 12,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC000000), Color(0x00000000)],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _TopBarButton(
            icon: Icons.arrow_back_ios_new_rounded,
            tooltip: 'Kembali',
            onPressed: isBusy ? null : onBack,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TopBarButton(
                icon: _flashIcon(flashMode),
                label: _flashLabel(flashMode),
                tooltip: 'Mode Flash',
                isActive: flashMode != FlashMode.off,
                onPressed: isBusy ? null : onCycleFlash,
              ),
              const SizedBox(width: 8),
              _TopBarButton(
                icon: timerSeconds == 0
                    ? Icons.timer_off_outlined
                    : Icons.timer_rounded,
                label: timerSeconds == 0 ? 'Off' : '${timerSeconds}s',
                tooltip: 'Timer Jepret',
                isActive: timerSeconds > 0,
                onPressed: isBusy ? null : onCycleTimer,
              ),
              const SizedBox(width: 8),
              _TopBarButton(
                icon: Icons.refresh_rounded,
                label: 'GPS',
                tooltip: 'Perbarui Lokasi & Cuaca',
                isLoading: isRefreshingData,
                onPressed: (isBusy || isRefreshingData) ? null : onRefreshData,
              ),
              const SizedBox(width: 8),
              _TopBarButton(
                icon: Icons.cameraswitch_rounded,
                tooltip: 'Ganti Kamera',
                onPressed: (isBusy || !canSwitchCamera) ? null : onSwitchCamera,
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _flashIcon(FlashMode mode) {
    switch (mode) {
      case FlashMode.auto:
        return Icons.flash_auto_rounded;
      case FlashMode.always:
      case FlashMode.torch:
        return Icons.flash_on_rounded;
      case FlashMode.off:
        return Icons.flash_off_rounded;
    }
  }

  String _flashLabel(FlashMode mode) {
    switch (mode) {
      case FlashMode.auto:
        return 'Auto';
      case FlashMode.always:
      case FlashMode.torch:
        return 'On';
      case FlashMode.off:
        return 'Off';
    }
  }
}

class _TopBarButton extends StatelessWidget {
  const _TopBarButton({
    required this.icon,
    required this.tooltip,
    this.label,
    this.isActive = false,
    this.isLoading = false,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final String? label;
  final bool isActive;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final fgColor = onPressed == null
        ? Colors.white38
        : (isActive ? const Color(0xFFFFD600) : Colors.white);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: label == null ? 10 : 11,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFFFD600),
                    ),
                  )
                else
                  Icon(icon, color: fgColor, size: 20),
                if (label != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    label!,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
