import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Covers [child] with a spinner and a line of text while [message] is set.
///
/// For waits the person must sit through, such as signing in: it is impossible
/// to miss, and it stops a second tap from starting the same thing twice.
class BusyOverlay extends StatelessWidget {
  final String? message;
  final Widget child;

  const BusyOverlay({super.key, required this.message, required this.child});

  @override
  Widget build(BuildContext context) {
    final text = message;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (text != null) ...[
          const ModalBarrier(dismissible: false, color: Color(0x73000000)),
          Center(
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 38,
                        height: 38,
                        child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 3.5),
                      ),
                      const SizedBox(height: 18),
                      Text(text,
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
