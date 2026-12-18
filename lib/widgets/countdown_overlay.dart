import 'package:material_ui/material_ui.dart';

/// Displays a centered countdown indicator during 3s / 5s timed captures.
class CountdownOverlay extends StatelessWidget {
  const CountdownOverlay({
    super.key,
    required this.secondsRemaining,
  });

  final int secondsRemaining;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Container(
            key: ValueKey<int>(secondsRemaining),
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFFFD600),
                width: 3,
              ),
            ),
            child: Text(
              '$secondsRemaining',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 54,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
