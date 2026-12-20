import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:yt_downloader/components/animations/motion.dart';

/// Shakes its child sideways when [ShakeController.shake] is called (invalid input).
class Shake extends StatefulWidget {
  final ShakeController controller;
  final Widget child;

  const Shake({super.key, required this.controller, required this.child});

  @override
  State<Shake> createState() => _ShakeState();
}

class ShakeController extends ChangeNotifier {
  void shake() => notifyListeners();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_run);
  }

  @override
  void didUpdateWidget(Shake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_run);
      widget.controller.addListener(_run);
    }
  }

  void _run() {
    if (Motion.reduced(context)) return;
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_run);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      child: widget.child,
      builder: (context, child) {
        final t = _anim.value;
        final dx = math.sin(t * math.pi * 6) * 9 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}
