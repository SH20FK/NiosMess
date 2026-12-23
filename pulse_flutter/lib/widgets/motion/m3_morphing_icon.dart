import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';

/// Material 3 Expressive morphing icon widget.
///
/// Smoothly morphs between icons using normalized spring physics ([M3SpringCurves.spatialDefault])
/// and expressive fade easing ([M3SpringCurves.expressiveDecel]).
class M3MorphingIcon extends StatefulWidget {
  const M3MorphingIcon({
    required this.icon,
    super.key,
    this.size = 24.0,
    this.color,
    this.duration = M3Durations.medium1,
    this.curve = M3SpringCurves.spatialDefault,
    this.semanticLabel,
  });

  /// The current icon to display.
  final IconData icon;

  /// Icon size.
  final double size;

  /// Icon color.
  final Color? color;

  /// Transition duration.
  final Duration duration;

  /// Spring curve for scale and rotation transforms.
  final Curve curve;

  /// Semantic label for accessibility.
  final String? semanticLabel;

  @override
  State<M3MorphingIcon> createState() => _M3MorphingIconState();
}

class _M3MorphingIconState extends State<M3MorphingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  CurvedAnimation? _scaleCurve;
  CurvedAnimation? _rotationCurve;
  CurvedAnimation? _fadeCurve;
  CurvedAnimation? _outFadeCurve;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _outFadeAnimation;

  late IconData _currentIcon;
  IconData? _previousIcon;
  late Widget _currentIconWidget;
  Widget? _previousIconWidget;

  Widget _buildIconWidget(IconData icon, {bool withSemantics = true}) => Icon(
    icon,
    size: widget.size,
    color: widget.color,
    semanticLabel: withSemantics ? widget.semanticLabel : null,
  );

  @override
  void initState() {
    super.initState();
    _currentIcon = widget.icon;
    _currentIconWidget = _buildIconWidget(_currentIcon);
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _buildAnimations();
  }

  void _buildAnimations() {
    _scaleCurve = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );
    _scaleAnimation = Tween<double>(
      begin: 0.35,
      end: 1.0,
    ).animate(_scaleCurve!);

    _rotationCurve = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );
    _rotationAnimation = Tween<double>(
      begin: -0.12,
      end: 0.0,
    ).animate(_rotationCurve!);

    // Opacity strictly bounded [0.0, 1.0] with expressiveDecel (no spring overshoot on alpha)
    _fadeCurve = CurvedAnimation(
      parent: _controller,
      curve: M3SpringCurves.expressiveDecel,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_fadeCurve!);

    // Matches previous ((1.0 - t) * 1.5).clamp(0.0, 1.0) timing 1:1
    _outFadeCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(1.0 / 3.0, 1.0, curve: Curves.linear),
    );
    _outFadeAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(_outFadeCurve!);
  }

  @override
  void didUpdateWidget(covariant M3MorphingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool iconPropsChanged = oldWidget.size != widget.size ||
        oldWidget.color != widget.color ||
        oldWidget.semanticLabel != widget.semanticLabel;
    if (oldWidget.icon != widget.icon) {
      _previousIcon = _currentIcon;
      _currentIcon = widget.icon;
      _previousIconWidget = _buildIconWidget(_previousIcon!, withSemantics: false);
      _currentIconWidget = _buildIconWidget(_currentIcon);
      _controller.forward(from: 0.0);
    } else if (iconPropsChanged) {
      _currentIconWidget = _buildIconWidget(_currentIcon);
      if (_previousIcon != null) {
        _previousIconWidget = _buildIconWidget(_previousIcon!, withSemantics: false);
      }
    }
  }

  @override
  void dispose() {
    _scaleCurve?.dispose();
    _rotationCurve?.dispose();
    _fadeCurve?.dispose();
    _outFadeCurve?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = context.reduceMotion;

    if (disableAnimations) {
      return _currentIconWidget;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        if (_controller.isCompleted || _previousIcon == null) {
          return _currentIconWidget;
        }

        // Outgoing icon (zero saveLayer via FadeTransition)
        final double outProgress = 1.0 - _controller.value;
        final Widget outgoing = FadeTransition(
          opacity: _outFadeAnimation,
          child: Transform.scale(
            scale: (0.35 + outProgress * 0.65).clamp(0.0, 1.0),
            child: _previousIconWidget,
          ),
        );

        // Incoming icon (zero saveLayer via FadeTransition)
        final Widget incoming = FadeTransition(
          opacity: _fadeAnimation,
          child: Transform.rotate(
            angle: _rotationAnimation.value * 2 * 3.141592653589793,
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: _currentIconWidget,
            ),
          ),
        );

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              outgoing,
              incoming,
            ],
          ),
        );
      },
    );
  }
}
