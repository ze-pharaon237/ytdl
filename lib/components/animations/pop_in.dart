import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';

/// Shows or hides its child with a small "pop" (scale with overshoot + fade).
class PopIn extends StatelessWidget {
  final bool visible;
  final Widget child;

  const PopIn({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context, Motion.medium);
    return AnimatedScale(
      scale: visible ? 1 : 0.4,
      duration: duration,
      curve: visible ? Curves.elasticOut : Curves.easeIn,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: Motion.of(context, Motion.fast),
        child: child,
      ),
    );
  }
}
