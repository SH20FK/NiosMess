import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/call_design_tokens.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';

/// Shared GPU-accelerated "M1-B Ethereal Veil + B6 Harmonic Ripple" fluid mesh.
///
/// Renders `assets/shaders/ethereal_mesh.frag` inside a [RepaintBoundary]
/// without triggering widget rebuilds per frame, and smoothly interpolates
/// OKLab-fed shader colors and theme brightness (`uLight`) whenever [scheme]
/// or [isReconnecting] changes. Falls back gracefully to a harmonic radial
/// gradient painter when shaders are unavailable (e.g. headless unit tests).
class EtherealRippleMesh extends StatefulWidget {
  const EtherealRippleMesh({
    required this.scheme,
    this.haze = 1.15,
    this.grain = 1.0,
    this.opacity = 1.0,
    this.collapseWhenZero = false,
    this.energy = 0.0,
    this.speed = 1.0,
    this.calmSurfaceMode = false,
    this.errorMood = false,
    this.isReconnecting = false,
    this.forceDarkBackdrop = false,
    this.respectWeakDevice = true,
    this.staticTime = 2.4,
    this.child,
    super.key,
  });

  final ColorScheme scheme;
  final double haze;
  final double grain;
  final double opacity;
  final bool collapseWhenZero;
  final double energy;
  final double speed;
  final bool calmSurfaceMode;
  final bool errorMood;
  final bool isReconnecting;
  final bool forceDarkBackdrop;
  final bool respectWeakDevice;
  final double staticTime;
  final Widget? child;

  /// Preloads and caches the shared fragment program once per isolate.
  static Future<ui.FragmentProgram?>? _programFuture;
  static ui.FragmentProgram? _cachedProgram;

  /// Warms up `assets/shaders/ethereal_mesh.frag` once per isolate.
  static Future<void> preload() async {
    await _loadProgram();
  }

  static Future<ui.FragmentProgram?> _loadProgram() {
    return _programFuture ??= ui.FragmentProgram.fromAsset(
      'assets/shaders/ethereal_mesh.frag',
    ).then<ui.FragmentProgram?>(
      (ui.FragmentProgram program) {
        _cachedProgram = program;
        return program;
      },
      onError: (_, _) => null,
    );
  }

  @override
  State<EtherealRippleMesh> createState() => _EtherealRippleMeshState();
}

class _EtherealRippleMeshState extends State<EtherealRippleMesh>
    with TickerProviderStateMixin {
  late final ValueNotifier<double> _timeNotifier;
  late final AnimationController _colorController;
  late final Listenable _repaint;

  Ticker? _ticker;
  Duration? _lastTick;
  double _accumulatedSeconds = 0.0;

  ProviderSubscription<bool>? _weakDeviceSub;
  bool _weakDevice = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;

  ui.FragmentProgram? _program;
  late _MeshPalette _fromPalette;
  late _MeshPalette _targetPalette;

  bool get _shouldAnimate {
    final double clampedOpacity = widget.opacity.clamp(0.0, 1.0);
    if (widget.collapseWhenZero && clampedOpacity <= 0.01) return false;
    return !_reduceMotion &&
        _tickerEnabled &&
        (!widget.respectWeakDevice || !_weakDevice);
  }

  @override
  void initState() {
    super.initState();
    _program = EtherealRippleMesh._cachedProgram;
    _accumulatedSeconds = widget.staticTime;
    _timeNotifier = ValueNotifier<double>(_accumulatedSeconds);
    _colorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 580),
      value: 1.0,
    );
    _repaint = Listenable.merge(<Listenable>[
      _timeNotifier,
      _colorController,
    ]);

    _targetPalette = _derivePalette();
    _fromPalette = _targetPalette;

    if (_program == null) {
      EtherealRippleMesh._loadProgram().then((ui.FragmentProgram? program) {
        if (!mounted || program == null) return;
        setState(() {
          _program = program;
        });
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = context.reduceMotion;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _subscribeWeakDeviceIfNeeded();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant EtherealRippleMesh oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.respectWeakDevice != widget.respectWeakDevice) {
      _subscribeWeakDeviceIfNeeded();
    }

    final _MeshPalette nextTarget = _derivePalette();
    if (nextTarget != _targetPalette) {
      _fromPalette = _currentPalette();
      _targetPalette = nextTarget;
      if (_shouldAnimate) {
        _colorController.forward(from: 0.0);
      } else {
        _colorController.value = 1.0;
      }
    }

    _syncTicker();
  }

  void _subscribeWeakDeviceIfNeeded() {
    if (!widget.respectWeakDevice) {
      _weakDeviceSub?.close();
      _weakDeviceSub = null;
      _weakDevice = false;
      return;
    }
    if (_weakDeviceSub != null) return;
    try {
      final ProviderContainer container = ProviderScope.containerOf(
        context,
        listen: false,
      );
      _weakDevice = container.read(
        uiSettingsProvider.select(
          (UiSettingsState s) => s.optimizeForWeakDevices,
        ),
      );
      _weakDeviceSub = container.listen<bool>(
        uiSettingsProvider.select(
          (UiSettingsState s) => s.optimizeForWeakDevices,
        ),
        (_, bool next) {
          if (_weakDevice == next) return;
          _weakDevice = next;
          _syncTicker();
        },
      );
    } catch (_) {
      _weakDevice = false;
    }
  }

  void _syncTicker() {
    final bool animate = _shouldAnimate;
    if (animate) {
      _ticker ??= createTicker(_onTick);
      if (!_ticker!.isActive) {
        _lastTick = null;
        _ticker!.start();
      }
    } else {
      if (_ticker != null && _ticker!.isActive) {
        _ticker!.stop();
      }
      _lastTick = null;
      if (!_reduceMotion && _colorController.isAnimating) {
        _colorController.value = 1.0;
      }
    }
  }

  void _onTick(Duration elapsed) {
    final Duration? prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;
    final double dt = ((elapsed - prev).inMicroseconds / 1000000.0)
        .clamp(0.0, 0.1)
        .toDouble();
    final double speedFactor = widget.speed.clamp(0.0, 3.0).toDouble();
    _accumulatedSeconds += dt * speedFactor;
    _timeNotifier.value = _accumulatedSeconds;
  }

  _MeshPalette _derivePalette() {
    final ColorScheme scheme = widget.scheme;
    if (widget.errorMood) {
      final bool isDark = scheme.brightness == Brightness.dark;
      if (isDark) {
        return _MeshPalette(
          c0: Color.lerp(scheme.surfaceContainerLowest, scheme.onSurface, 0.06)!,
          c1: Color.lerp(scheme.surfaceContainerLow, scheme.error, 0.14)!,
          c2: Color.lerp(scheme.surfaceContainer, scheme.onSurfaceVariant, 0.18)!,
          c3: Color.lerp(scheme.surfaceContainerHigh, scheme.errorContainer, 0.18)!,
          light: 0.0,
        );
      }
      return _MeshPalette(
        c0: Color.lerp(scheme.surfaceContainerLow, scheme.errorContainer, 0.16)!,
        c1: Color.lerp(scheme.surfaceContainer, scheme.outlineVariant, 0.28)!,
        c2: Color.lerp(scheme.surfaceContainerHigh, scheme.error, 0.12)!,
        c3: Color.lerp(scheme.surface, scheme.outlineVariant, 0.18)!,
        light: 1.0,
      );
    }

    if (widget.forceDarkBackdrop) {
      final Color primaryOrb = widget.isReconnecting
          ? scheme.error
          : scheme.primary;
      final Color secondaryOrb = widget.isReconnecting
          ? scheme.errorContainer
          : scheme.tertiary;
      final Color accentOrb = scheme.secondary;
      return _MeshPalette(
        c0: CallTokens.darkSurface,
        c1: Color.lerp(CallTokens.darkSurface, accentOrb, 0.30)!,
        c2: Color.lerp(CallTokens.darkSurface, primaryOrb, 0.56)!,
        c3: Color.lerp(CallTokens.darkSurface, secondaryOrb, 0.48)!,
        light: 0.0,
      );
    }

    final bool isDark = scheme.brightness == Brightness.dark;
    if (widget.calmSurfaceMode) {
      if (isDark) {
        return _MeshPalette(
          c0: Color.lerp(scheme.surfaceContainerLowest, scheme.primaryContainer, 0.30)!,
          c1: Color.lerp(scheme.surfaceContainerLow, scheme.primary, 0.22)!,
          c2: Color.lerp(scheme.surfaceContainerLowest, scheme.tertiaryContainer, 0.34)!,
          c3: Color.lerp(scheme.surfaceContainerLow, scheme.secondary, 0.24)!,
          light: 0.0,
        );
      }
      return _MeshPalette(
        c0: Color.lerp(scheme.surface, scheme.primaryContainer, 0.42)!,
        c1: Color.lerp(scheme.surfaceContainerLow, scheme.secondaryContainer, 0.48)!,
        c2: Color.lerp(scheme.surfaceContainerLow, scheme.tertiaryContainer, 0.36)!,
        c3: Color.lerp(scheme.surface, scheme.primary, 0.14)!,
        light: 1.0,
      );
    }

    if (isDark) {
      return _MeshPalette(
        c0: Color.lerp(scheme.surfaceContainerLowest, scheme.primaryContainer, 0.58)!,
        c1: Color.lerp(scheme.surfaceContainerHigh, scheme.tertiaryContainer, 0.68)!,
        c2: scheme.primary,
        c3: scheme.tertiary,
        light: 0.0,
      );
    }

    // Light mode: keep rich mid-tone chroma so the veil stays luminous and
    // clearly legible rather than washing out toward white.
    return _MeshPalette(
      c0: Color.lerp(scheme.primaryContainer, scheme.primary, 0.30)!,
      c1: Color.lerp(scheme.tertiaryContainer, scheme.tertiary, 0.34)!,
      c2: Color.lerp(scheme.secondaryContainer, scheme.primary, 0.58)!,
      c3: Color.lerp(scheme.tertiary, scheme.secondary, 0.44)!,
      light: 1.0,
    );
  }

  _MeshPalette _currentPalette() {
    final double t = M3SpringCurves.expressiveStandard.transform(
      _colorController.value.clamp(0.0, 1.0),
    );
    return _MeshPalette.lerp(_fromPalette, _targetPalette, t);
  }

  @override
  void dispose() {
    _weakDeviceSub?.close();
    _ticker?.dispose();
    _colorController.dispose();
    _timeNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double clampedOpacity = widget.opacity.clamp(0.0, 1.0);
    if (widget.collapseWhenZero && clampedOpacity <= 0.01) {
      return widget.child ?? const SizedBox.shrink();
    }

    final Widget meshPaint = RepaintBoundary(
      child: CustomPaint(
        painter: _EtherealRipplePainter(
          program: _program,
          timeNotifier: _timeNotifier,
          colorAnimation: _colorController,
          fromPalette: _fromPalette,
          targetPalette: _targetPalette,
          haze: widget.haze,
          grain: widget.grain,
          energy: widget.energy.clamp(0.0, 1.0),
          opacity: clampedOpacity,
          animate: _shouldAnimate,
          staticTime: widget.staticTime,
          repaint: _repaint,
        ),
      ),
    );

    if (widget.child == null) {
      return meshPaint;
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        meshPaint,
        widget.child!,
      ],
    );
  }
}

@immutable
class _MeshPalette {
  const _MeshPalette({
    required this.c0,
    required this.c1,
    required this.c2,
    required this.c3,
    required this.light,
  });

  final Color c0;
  final Color c1;
  final Color c2;
  final Color c3;
  final double light;

  static _MeshPalette lerp(_MeshPalette a, _MeshPalette b, double t) {
    return _MeshPalette(
      c0: Color.lerp(a.c0, b.c0, t)!,
      c1: Color.lerp(a.c1, b.c1, t)!,
      c2: Color.lerp(a.c2, b.c2, t)!,
      c3: Color.lerp(a.c3, b.c3, t)!,
      light: ui.lerpDouble(a.light, b.light, t) ?? b.light,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _MeshPalette &&
        other.c0 == c0 &&
        other.c1 == c1 &&
        other.c2 == c2 &&
        other.c3 == c3 &&
        other.light == light;
  }

  @override
  int get hashCode => Object.hash(c0, c1, c2, c3, light);
}

class _EtherealRipplePainter extends CustomPainter {
  const _EtherealRipplePainter({
    required this.program,
    required this.timeNotifier,
    required this.colorAnimation,
    required this.fromPalette,
    required this.targetPalette,
    required this.haze,
    required this.grain,
    required this.energy,
    required this.opacity,
    required this.animate,
    required this.staticTime,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ui.FragmentProgram? program;
  final ValueNotifier<double> timeNotifier;
  final Animation<double> colorAnimation;
  final _MeshPalette fromPalette;
  final _MeshPalette targetPalette;
  final double haze;
  final double grain;
  final double energy;
  final double opacity;
  final bool animate;
  final double staticTime;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0.005) return;

    final double colorT = M3SpringCurves.expressiveStandard.transform(
      colorAnimation.value.clamp(0.0, 1.0),
    );
    final _MeshPalette palette = _MeshPalette.lerp(
      fromPalette,
      targetPalette,
      colorT,
    );
    final double time = animate ? timeNotifier.value : staticTime;

    final ui.FragmentProgram? frag = program;
    if (frag != null) {
      final ui.FragmentShader shader = frag.fragmentShader();
      shader.setFloat(0, size.width);
      shader.setFloat(1, size.height);
      shader.setFloat(2, time);
      shader.setFloat(3, haze);
      shader.setFloat(4, grain);
      shader.setFloat(5, palette.light);
      shader.setFloat(6, energy);
      shader.setFloat(7, opacity);
      shader.setFloat(8, palette.c0.r);
      shader.setFloat(9, palette.c0.g);
      shader.setFloat(10, palette.c0.b);
      shader.setFloat(11, palette.c1.r);
      shader.setFloat(12, palette.c1.g);
      shader.setFloat(13, palette.c1.b);
      shader.setFloat(14, palette.c2.r);
      shader.setFloat(15, palette.c2.g);
      shader.setFloat(16, palette.c2.b);
      shader.setFloat(17, palette.c3.r);
      shader.setFloat(18, palette.c3.g);
      shader.setFloat(19, palette.c3.b);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
      return;
    }

    _paintFallback(canvas, size, palette, time);
  }

  void _paintFallback(
    Canvas canvas,
    Size size,
    _MeshPalette palette,
    double time,
  ) {
    final Rect bounds = Offset.zero & size;
    final Paint basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          palette.c0.withValues(alpha: opacity),
          palette.c1.withValues(alpha: opacity),
        ],
      ).createShader(bounds);
    canvas.drawRect(bounds, basePaint);

    final double t = time * 0.32;
    final double diag = math.max(size.width, size.height);
    final double boost = 1.0 + energy * 0.22;

    void drawWaveOrb({
      required double cx,
      required double cy,
      required double radius,
      required Color color,
      required double alpha,
    }) {
      final double effectiveAlpha = (alpha * opacity).clamp(0.0, 1.0);
      if (effectiveAlpha <= 0.005) return;
      final Offset center = Offset(cx * size.width, cy * size.height);
      final Rect orbRect = Rect.fromCircle(center: center, radius: radius);
      final Paint paint = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: effectiveAlpha),
            color.withValues(alpha: effectiveAlpha * 0.45),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.52, 1.0],
        ).createShader(orbRect);
      canvas.drawCircle(center, radius, paint);
    }

    drawWaveOrb(
      cx: 0.25 + 0.14 * math.cos(t * 0.7),
      cy: 0.32 + 0.16 * math.sin(t * 0.5),
      radius: diag * 0.62 * boost,
      color: palette.c2,
      alpha: 0.58 + energy * 0.14,
    );
    drawWaveOrb(
      cx: 0.76 + 0.14 * math.sin(t * 0.6),
      cy: 0.34 + 0.18 * math.cos(t * 0.8),
      radius: diag * 0.58,
      color: palette.c3,
      alpha: 0.52,
    );
    drawWaveOrb(
      cx: 0.50 + 0.15 * math.cos(t * 0.9 + 1.5),
      cy: 0.78 + 0.12 * math.sin(t * 0.5 + 1.1),
      radius: diag * 0.54,
      color: Color.lerp(palette.c1, palette.c2, 0.5)!,
      alpha: 0.46,
    );
  }

  @override
  bool shouldRepaint(covariant _EtherealRipplePainter oldDelegate) =>
      oldDelegate.program != program ||
      oldDelegate.fromPalette != fromPalette ||
      oldDelegate.targetPalette != targetPalette ||
      oldDelegate.haze != haze ||
      oldDelegate.grain != grain ||
      oldDelegate.energy != energy ||
      oldDelegate.opacity != opacity ||
      oldDelegate.animate != animate ||
      oldDelegate.staticTime != staticTime;
}
