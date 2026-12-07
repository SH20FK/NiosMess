import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/widgets/effects/ethereal_ripple_mesh.dart';

/// Audio-reactive ambient mesh backdrop for NiosMess call screens powered by
/// [EtherealRippleMesh] over [CallTokens.darkSurface].
/// Intensifies its glow smoothly while [isSpeaking] is true, shifts accents
/// when [isReconnecting] is true, and freezes cleanly on [context.reduceMotion].
class CallAmbientMesh extends StatefulWidget {
  const CallAmbientMesh({
    required this.scheme,
    this.isSpeaking = false,
    this.isReconnecting = false,
    this.child,
    super.key,
  });

  final ColorScheme scheme;
  final bool isSpeaking;
  final bool isReconnecting;
  final Widget? child;

  @override
  State<CallAmbientMesh> createState() => _CallAmbientMeshState();
}

class _CallAmbientMeshState extends State<CallAmbientMesh>
    with SingleTickerProviderStateMixin {
  late final AnimationController _energyController;

  @override
  void initState() {
    super.initState();
    _energyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.isSpeaking ? 1.0 : 0.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion || !TickerMode.valuesOf(context).enabled) {
      if (_energyController.isAnimating) {
        _energyController.stop();
      }
      _energyController.value = widget.isSpeaking ? 1.0 : 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant CallAmbientMesh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSpeaking != widget.isSpeaking) {
      if (context.reduceMotion || !TickerMode.valuesOf(context).enabled) {
        _energyController.value = widget.isSpeaking ? 1.0 : 0.0;
      } else {
        _energyController.animateTo(
          widget.isSpeaking ? 1.0 : 0.0,
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _energyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _energyController,
      builder: (BuildContext context, Widget? child) {
        return EtherealRippleMesh(
          scheme: widget.scheme,
          haze: 0.88,
          grain: 0.65,
          opacity: 1.0,
          energy: _energyController.value,
          isReconnecting: widget.isReconnecting,
          forceDarkBackdrop: true,
          respectWeakDevice: false,
          staticTime: 2.2,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
