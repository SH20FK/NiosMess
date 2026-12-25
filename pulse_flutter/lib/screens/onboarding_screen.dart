import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/session_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/about/morphing_brand_mark.dart';
import 'package:pulse_flutter/widgets/m3_organic_background.dart';

class _AtmospherePreset {
  const _AtmospherePreset(this.id, this.seed);

  final String id;
  final Color seed;
}

const List<_AtmospherePreset> _kAtmospherePresets = <_AtmospherePreset>[
  _AtmospherePreset('forest', Color(0xFF006B4C)),
  _AtmospherePreset('sea', Color(0xFF036496)),
  _AtmospherePreset('dawn', Color(0xFFA93B1A)),
  _AtmospherePreset('slate', Color(0xFF475550)),
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const int _totalSlides = 4;

  final GlobalKey _stagePageKey = GlobalKey();
  late final PageController _pageController;
  late final AnimationController _energyController;

  int _index = 0;
  bool _isPlayingWave = false;
  bool _privacyProtected = false;
  bool _spoilerHidden = false;

  String? _selectedLanguageCode;
  AppTimeZoneMode _timeZoneMode = AppTimeZoneMode.auto;
  String _selectedTimeZoneId = 'Europe/Moscow';
  late String _deviceTzName;
  late String _deviceOffsetLabel;

  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _energyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1.0,
    );

    final UiSettingsState settings = ref.read(uiSettingsProvider);
    _selectedLanguageCode = settings.localeCode;
    _timeZoneMode = settings.timeZoneMode;

    final DateTime deviceNow = DateTime.now();
    _deviceTzName = deviceNow.timeZoneName;
    final Duration offset = deviceNow.timeZoneOffset;
    _deviceOffsetLabel =
        '${offset.isNegative ? '-' : '+'}${offset.inHours.abs().toString().padLeft(2, '0')}:${(offset.inMinutes.abs() % 60).toString().padLeft(2, '0')}';

    _selectedTimeZoneId =
        settings.timeZoneId ?? _findClosestZone(deviceNow.timeZoneOffset);
  }

  String _findClosestZone(Duration deviceOffset) {
    for (final AppTimeZoneOption option in appTimeZoneOptions) {
      if (option.id.toLowerCase().contains(_deviceTzName.toLowerCase())) {
        return option.id;
      }
    }
    return 'Europe/Moscow';
  }

  void _pulseShader() {
    if (context.reduceMotion) return;
    _energyController.forward(from: 0.0);
  }

  void _startClockTimerIfNeeded() {
    if (_index == 3 && _clockTimer == null) {
      _now = DateTime.now();
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _index == 3) {
          setState(() => _now = DateTime.now());
        }
      });
    } else if (_index != 3 && _clockTimer != null) {
      _clockTimer?.cancel();
      _clockTimer = null;
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _energyController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  String _atmosphereLabel(BuildContext context, String id) {
    final l10n = context.l10n;
    return switch (id) {
      'forest' => l10n.onboardingAtmoForest,
      'sea' => l10n.onboardingAtmoSea,
      'dawn' => l10n.onboardingAtmoDawn,
      _ => l10n.onboardingAtmoSlate,
    };
  }

  Future<void> _handleGetStarted() async {
    HapticService.tap();
    await ref.read(sessionProvider.notifier).completeOnboarding();
    if (!mounted) return;
    final bool authenticated = ref.read(authProvider).isAuthenticated;
    if (authenticated) {
      context.go('/main/chats');
    } else {
      context.go('/login');
    }
  }

  void _goToPage(int target) {
    HapticService.selection();
    if (context.reduceMotion || !_pageController.hasClients) {
      _pageController.jumpToPage(target);
      return;
    }
    _pageController.animateToPage(
      target,
      duration: M3Durations.medium3,
      curve: M3SpringCurves.spatialDefault,
    );
  }

  void _handleSkip() => _goToPage(_totalSlides - 1);

  void _handleBack() {
    if (_index > 0) _goToPage(_index - 1);
  }

  void _handleNext() {
    if (_index < _totalSlides - 1) {
      _goToPage(_index + 1);
    } else {
      _handleGetStarted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = context.reduceMotion;
    final Color currentSeed = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.seedColor),
    );
    final ThemeMode currentThemeMode = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.themeMode),
    );

    return AnimatedBuilder(
      animation: _energyController,
      builder: (BuildContext context, Widget? child) {
        final double energy = reduceMotion
            ? 0.0
            : (1.0 - _energyController.value) * 0.72;
        return M3OrganicBackground(
          useLiveCanvas: true,
          fullBleedContent: true,
          showBackButton: false,
          showThemeToggle: false,
          canvasEnergy: energy,
          child: child!,
        );
      },
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= 720;
            return Column(
              children: <Widget>[
                _buildTopBar(
                  context: context,
                  scheme: scheme,
                  currentSeed: currentSeed,
                  isWide: isWide,
                ),
                Expanded(
                  child: PageView.builder(
                    key: _stagePageKey,
                    controller: _pageController,
                    onPageChanged: (int index) {
                      if (ref.read(uiSettingsProvider).haptics) {
                        HapticService.tap();
                      }
                      setState(() {
                        _index = index;
                        if (index != 1) _isPlayingWave = false;
                      });
                      _startClockTimerIfNeeded();
                    },
                    itemCount: _totalSlides,
                    itemBuilder: (BuildContext context, int index) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: switch (index) {
                            0 => _buildWelcomeSlide(
                              context,
                              scheme,
                              textTheme,
                              isWide,
                            ),
                            1 => _buildCallsSlide(
                              context,
                              scheme,
                              textTheme,
                              isWide,
                            ),
                            2 => _buildPrivacySlide(
                              context,
                              scheme,
                              textTheme,
                              isWide,
                            ),
                            _ => _buildRegionSlide(
                              context,
                              scheme,
                              textTheme,
                              currentThemeMode,
                              isWide,
                            ),
                          },
                        ),
                      );
                    },
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: _buildFooter(
                      context: context,
                      scheme: scheme,
                      textTheme: textTheme,
                      reduceMotion: reduceMotion,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required BuildContext context,
    required ColorScheme scheme,
    required Color currentSeed,
    required bool isWide,
  }) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final Widget wordmark = Text(
      context.l10n.appName,
      style: TextStyle(
        fontFamily: AppFonts.headline,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: scheme.onSurface,
      ),
    );

    final Widget switcher = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(
          color: scheme.surfaceContainerHigh.withValues(
            alpha: isDark ? 0.56 : 0.72,
          ),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: _kAtmospherePresets.map((_AtmospherePreset preset) {
            final bool selected =
                currentSeed.toARGB32() == preset.seed.toARGB32();
            return Material(
              color: selected ? scheme.primary : Colors.transparent,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticService.selection();
                  final notifier = ref.read(uiSettingsProvider.notifier);
                  notifier.setUseSystemDynamic(false);
                  notifier.setSeedColor(preset.seed);
                  _pulseShader();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    _atmosphereLabel(context, preset.id),
                    style: TextStyle(
                      fontFamily: AppFonts.ui,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            );
          }).toList(growable: false),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 32 : 20,
        vertical: 12,
      ),
      child: isWide
          ? Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[wordmark, switcher],
            )
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: <Widget>[wordmark, switcher],
            ),
    );
  }

  Widget _buildWelcomeSlide(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    bool isWide,
  ) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 24, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          MorphingBrandMark(
            size: isWide ? 104 : 96,
            onEasterEgg: _pulseShader,
          ),
          const SizedBox(height: 28),
          Text(
            context.l10n.onboardingWelcomeTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.headline,
              fontSize: isWide ? 48 : 36,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              context.l10n.onboardingWelcomeDesc,
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallsSlide(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    bool isWide,
  ) {
    final bool isDark = scheme.brightness == Brightness.dark;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 24, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            context.l10n.onboardingSlide1Title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.headline,
              fontSize: isWide ? 38 : 30,
              height: 1.05,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              context.l10n.onboardingSlide1Desc,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 28),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHigh.withValues(
                        alpha: isDark ? 0.72 : 0.86,
                      ),
                      shape: const RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                          bottomLeft: Radius.circular(6),
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Text(
                        context.l10n.onboardingVoiceSampleIn,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.primary,
                      shape: const RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                          bottomRight: Radius.circular(6),
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Text(
                        context.l10n.onboardingVoiceSampleOut,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                _AcousticWaveBar(
                  playing: _isPlayingWave,
                  color: scheme.primary,
                  inactiveColor: scheme.outlineVariant,
                ),
                const SizedBox(height: 16),
                Center(
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      HapticService.selection();
                      setState(() => _isPlayingWave = !_isPlayingWave);
                      _pulseShader();
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      _isPlayingWave ? AppSymbols.pause : AppSymbols.playArrow,
                      size: 20,
                    ),
                    label: Text(
                      _isPlayingWave
                          ? context.l10n.onboardingVoiceStop
                          : context.l10n.onboardingVoicePreview,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacySlide(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    bool isWide,
  ) {
    final bool isDark = scheme.brightness == Brightness.dark;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 24, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            context.l10n.onboardingPrivacyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.headline,
              fontSize: isWide ? 38 : 30,
              height: 1.05,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              context.l10n.onboardingPrivacyDesc,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 24),
          // One single cohesive Protection Card over the live canvas.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: scheme.surfaceContainerHigh.withValues(
                alpha: isDark ? 0.72 : 0.86,
              ),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(AppShape.card),
                side: BorderSide(
                  color: _privacyProtected
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Top bar: lock icon, fingerprint, M3E switch.
                    Row(
                      children: <Widget>[
                        Icon(
                          AppSymbols.lock,
                          size: 20,
                          color: _privacyProtected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '4F9A · 8C2E · 1B7D · 90E3',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(
                              textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    letterSpacing: 0.4,
                                  ) ??
                                  const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        Semantics(
                          label: context.l10n.onboardingPrivacySwitchLabel,
                          child: Switch(
                            key: const ValueKey('onboarding-privacy-switch'),
                            value: _privacyProtected,
                            onChanged: (bool value) {
                              HapticService.selection();
                              setState(() {
                                _privacyProtected = value;
                                if (!value) _spoilerHidden = false;
                              });
                              _pulseShader();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Interactive E2EE message + attachment preview.
                    Semantics(
                      button: true,
                      label: context.l10n.onboardingPrivacyTapHint,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          HapticService.selection();
                          setState(() => _spoilerHidden = !_spoilerHidden);
                          _pulseShader();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: ShapeDecoration(
                            color: scheme.surface.withValues(
                              alpha: isDark ? 0.56 : 0.76,
                            ),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Stack(
                            children: <Widget>[
                              AnimatedOpacity(
                                opacity: _spoilerHidden ? 0.08 : 1.0,
                                duration: context.reduceMotion
                                    ? Duration.zero
                                    : M3Durations.effectsDefault,
                                curve: M3SpringCurves.effectsDefault,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      context.l10n.onboardingPrivacySampleMsg,
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: scheme.onSurface,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        Icon(
                                          AppSymbols.photoLibrary,
                                          size: 16,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            context
                                                .l10n
                                                .onboardingPrivacySampleFile,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (_spoilerHidden)
                                Positioned.fill(
                                  child: _SpoilerParticleVeil(
                                    color: scheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Live metadata status footer.
                    AnimatedSwitcher(
                      duration: context.reduceMotion
                          ? Duration.zero
                          : M3Durations.effectsDefault,
                      switchInCurve: M3SpringCurves.effectsDefault,
                      switchOutCurve: M3SpringCurves.effectsFast,
                      child: _privacyProtected
                          ? Row(
                              key: const ValueKey('privacy-clean'),
                              children: <Widget>[
                                Icon(
                                  AppSymbols.shield,
                                  size: 18,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.l10n.onboardingPrivacyMetaClean,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              key: const ValueKey('privacy-raw'),
                              children: <Widget>[
                                Icon(
                                  AppSymbols.locationOn,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.l10n.onboardingPrivacyMetaRaw,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.onboardingPrivacyTapHint,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegionSlide(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    ThemeMode currentThemeMode,
    bool isWide,
  ) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final List<({String? code, String name})> langOptions =
        <({String? code, String name})>[
          (code: null, name: context.l10n.commonSystem),
          (code: 'ru', name: 'Русский'),
          (code: 'en', name: 'English'),
        ];

    final List<({ThemeMode mode, String label})> themeOptions =
        <({ThemeMode mode, String label})>[
          (mode: ThemeMode.system, label: context.l10n.themeModeSystem),
          (mode: ThemeMode.dark, label: context.l10n.themeModeDark),
          (mode: ThemeMode.light, label: context.l10n.themeModeLight),
        ];

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isWide ? 32 : 24, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatFullDateTime(_now),
              style: AppTypography.tabular(
                TextStyle(
                  fontFamily: AppFonts.headline,
                  fontSize: isWide ? 36 : 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.setupLanguageTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.headline,
              fontSize: isWide ? 30 : 24,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 18),
          // Language connected button group (14dp outer / 10dp inner).
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              key: const ValueKey('onboarding-language'),
              padding: const EdgeInsets.all(4),
              decoration: ShapeDecoration(
                color: scheme.surfaceContainerHigh.withValues(
                  alpha: isDark ? 0.64 : 0.78,
                ),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Row(
                children: langOptions.map((lang) {
                  final bool selected = _selectedLanguageCode == lang.code;
                  return Expanded(
                    child: Material(
                      color: selected ? scheme.primary : Colors.transparent,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selectedLanguageCode = lang.code);
                          ref
                              .read(uiSettingsProvider.notifier)
                              .setLocaleCode(lang.code);
                        },
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              lang.name,
                              maxLines: 1,
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: selected
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Theme connected button group.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: ShapeDecoration(
                color: scheme.surfaceContainerHigh.withValues(
                  alpha: isDark ? 0.64 : 0.78,
                ),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Row(
                children: themeOptions.map((item) {
                  final bool selected = currentThemeMode == item.mode;
                  return Expanded(
                    child: Material(
                      color: selected ? scheme.primary : Colors.transparent,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          HapticService.selection();
                          ref
                              .read(uiSettingsProvider.notifier)
                              .setThemeMode(item.mode);
                        },
                        child: Container(
                          height: 42,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              item.label,
                              maxLines: 1,
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: selected
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(growable: false),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Asymmetric M3E TimeZone selector.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildAsymmetricTimeZoneTile(
                  scheme: scheme,
                  textTheme: textTheme,
                  selected: _timeZoneMode == AppTimeZoneMode.auto,
                  isTop: true,
                  icon: AppSymbols.schedule,
                  title: context.l10n.commonAutomatic,
                  subtitle: '$_deviceTzName (UTC$_deviceOffsetLabel)',
                  trailingIcon: _timeZoneMode == AppTimeZoneMode.auto
                      ? AppSymbols.check
                      : null,
                  onTap: () {
                    HapticService.selection();
                    setState(() => _timeZoneMode = AppTimeZoneMode.auto);
                    ref
                        .read(uiSettingsProvider.notifier)
                        .useAutomaticTimeZone();
                  },
                ),
                const SizedBox(height: 2),
                _buildAsymmetricTimeZoneTile(
                  scheme: scheme,
                  textTheme: textTheme,
                  selected: _timeZoneMode == AppTimeZoneMode.manual,
                  isTop: false,
                  icon: AppSymbols.language,
                  title: context.l10n.commonManual,
                  subtitle: _selectedTimeZoneId,
                  trailingIcon: _timeZoneMode == AppTimeZoneMode.manual
                      ? AppSymbols.check
                      : AppSymbols.chevronRight,
                  onTap: () async {
                    HapticService.selection();
                    setState(() => _timeZoneMode = AppTimeZoneMode.manual);
                    ref
                        .read(uiSettingsProvider.notifier)
                        .setTimeZoneMode(AppTimeZoneMode.manual);
                    await _showTimeZonePicker();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAsymmetricTimeZoneTile({
    required ColorScheme scheme,
    required TextTheme textTheme,
    required bool selected,
    required bool isTop,
    required IconData icon,
    required String title,
    required String subtitle,
    required IconData? trailingIcon,
    required VoidCallback onTap,
  }) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final BorderRadius radius = BorderRadius.vertical(
      top: Radius.circular(isTop ? 16 : 4),
      bottom: Radius.circular(isTop ? 4 : 16),
    );
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: isDark ? 0.72 : 0.85)
          : scheme.surfaceContainerHigh.withValues(
              alpha: isDark ? 0.64 : 0.78,
            ),
      shape: RoundedSuperellipseBorder(borderRadius: radius),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 20,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: selected
                            ? scheme.onPrimaryContainer.withValues(alpha: 0.8)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailingIcon != null)
                Icon(
                  trailingIcon,
                  size: 20,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter({
    required BuildContext context,
    required ColorScheme scheme,
    required TextTheme textTheme,
    required bool reduceMotion,
  }) {
    final bool isLast = _index == _totalSlides - 1;
    final String primaryLabel = isLast
        ? context.l10n.onboardingGetStarted
        : context.l10n.onboardingNext;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StepIndicatorBar(
            currentIndex: _index,
            count: _totalSlides,
            scheme: scheme,
            onSelect: _goToPage,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Row(
              children: <Widget>[
                Flexible(
                  child: TextButton(
                    onPressed: _index == 0 ? _handleSkip : _handleBack,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      foregroundColor: scheme.onSurfaceVariant,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _index == 0
                            ? context.l10n.commonSkip
                            : context.l10n.commonBack,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: _handleNext,
                      style: FilledButton.styleFrom(
                        elevation: 0,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(AppShape.field),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          primaryLabel,
                          maxLines: 1,
                          style: textTheme.labelLarge?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showTimeZonePicker() async {
    final TextEditingController searchController = TextEditingController();
    String query = '';

    try {
      await AppModal.showSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (BuildContext sheetContext) {
          final ColorScheme scheme = Theme.of(sheetContext).colorScheme;
          final TextTheme textTheme = Theme.of(sheetContext).textTheme;

          return StatefulBuilder(
            builder: (BuildContext ctx, StateSetter setModalState) {
              final List<AppTimeZoneOption> filteredZones = appTimeZoneOptions
                  .where((AppTimeZoneOption option) {
                    final String hay = '${option.label} ${option.id}'
                        .toLowerCase();
                    return hay.contains(query.toLowerCase());
                  })
                  .toList(growable: false);

              return Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 8,
                  bottom: 16 + MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: context.l10n.languageRegionSearchTimeZones,
                        prefixIcon: const Icon(AppSymbols.search),
                      ),
                      onChanged: (String val) {
                        setModalState(() => query = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: filteredZones.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (BuildContext _, int idx) {
                          final AppTimeZoneOption option = filteredZones[idx];
                          final bool selected =
                              option.id == _selectedTimeZoneId;
                          return Material(
                            color: selected
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerLow,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                setState(() {
                                  _selectedTimeZoneId = option.id;
                                  _timeZoneMode = AppTimeZoneMode.manual;
                                });
                                ref
                                    .read(uiSettingsProvider.notifier)
                                    .useManualTimeZone(option.id);
                                Navigator.of(sheetContext).pop();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        option.label,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: selected
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      option.currentOffsetLabel(),
                                      style: AppTypography.tabular(
                                        textTheme.bodySmall?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ) ??
                                            const TextStyle(),
                                      ),
                                    ),
                                    if (selected) ...<Widget>[
                                      const SizedBox(width: 8),
                                      Icon(
                                        AppSymbols.check,
                                        color: scheme.primary,
                                        size: 18,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    } finally {
      searchController.dispose();
    }
  }
}

class _StepIndicatorBar extends StatelessWidget {
  const _StepIndicatorBar({
    required this.currentIndex,
    required this.count,
    required this.scheme,
    required this.onSelect,
  });

  final int currentIndex;
  final int count;
  final ColorScheme scheme;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(count, (int i) {
        final bool active = i == currentIndex;
        return Semantics(
          button: true,
          selected: active,
          label: '${i + 1} / $count',
          child: InkWell(
            key: ValueKey<String>('onboarding-step-$i'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(i),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: AnimatedContainer(
                  duration: context.reduceMotion
                      ? Duration.zero
                      : M3Durations.spatialFast,
                  curve: M3SpringCurves.spatialFast,
                  width: active ? 28 : 10,
                  height: 4,
                  decoration: BoxDecoration(
                    color: active ? scheme.primary : scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Lightweight acoustic bar wave animated by a controlled [Ticker] only when playing.
class _AcousticWaveBar extends StatefulWidget {
  const _AcousticWaveBar({
    required this.playing,
    required this.color,
    required this.inactiveColor,
  });

  final bool playing;
  final Color color;
  final Color inactiveColor;

  @override
  State<_AcousticWaveBar> createState() => _AcousticWaveBarState();
}

class _AcousticWaveBarState extends State<_AcousticWaveBar>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _phase = ValueNotifier<double>(0.0);
  Ticker? _ticker;
  Duration? _lastTick;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _AcousticWaveBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) _syncTicker();
  }

  void _syncTicker() {
    final bool shouldRun =
        mounted && widget.playing && !context.reduceMotion;
    if (shouldRun) {
      _ticker ??= createTicker((Duration elapsed) {
        final Duration? prev = _lastTick;
        _lastTick = elapsed;
        if (prev == null) return;
        _phase.value += (elapsed - prev).inMicroseconds / 1000000.0;
      });
      if (!_ticker!.isActive) {
        _lastTick = null;
        _ticker!.start();
      }
    } else {
      _ticker?.stop();
      _lastTick = null;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: 44,
        child: CustomPaint(
          painter: _AcousticWavePainter(
            phase: _phase,
            playing: widget.playing,
            color: widget.color,
            inactiveColor: widget.inactiveColor,
          ),
        ),
      ),
    );
  }
}

class _AcousticWavePainter extends CustomPainter {
  _AcousticWavePainter({
    required this.phase,
    required this.playing,
    required this.color,
    required this.inactiveColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool playing;
  final Color color;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 28;
    final double gap = size.width / barCount;
    final double barWidth = (gap * 0.48).clamp(2.5, 4.5);
    final Paint paint = Paint()
      ..color = playing ? color : inactiveColor
      ..style = PaintingStyle.fill;

    final double t = phase.value;
    for (int i = 0; i < barCount; i++) {
      final double norm = i / (barCount - 1);
      final double envelope = math.sin(norm * math.pi);
      final double wave = playing
          ? (0.5 + 0.5 * math.sin(t * 5.2 + i * 0.48))
          : (0.45 + 0.35 * math.sin(i * 0.7));
      final double h = (6 + envelope * wave * (size.height - 8)).clamp(
        6.0,
        size.height,
      );
      final double x = i * gap + (gap - barWidth) * 0.5;
      final double y = (size.height - h) * 0.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, barWidth, h),
          Radius.circular(barWidth * 0.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_AcousticWavePainter old) =>
      old.playing != playing ||
      old.color != color ||
      old.inactiveColor != inactiveColor;
}

/// Lightweight privacy spoiler veil drawn with a controlled [Ticker].
class _SpoilerParticleVeil extends StatefulWidget {
  const _SpoilerParticleVeil({required this.color});

  final Color color;

  @override
  State<_SpoilerParticleVeil> createState() => _SpoilerParticleVeilState();
}

class _SpoilerParticleVeilState extends State<_SpoilerParticleVeil>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _phase = ValueNotifier<double>(0.0);
  Ticker? _ticker;
  Duration? _lastTick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!context.reduceMotion) {
      _ticker ??= createTicker((Duration elapsed) {
        final Duration? prev = _lastTick;
        _lastTick = elapsed;
        if (prev == null) return;
        _phase.value += (elapsed - prev).inMicroseconds / 1000000.0;
      });
      if (!_ticker!.isActive) _ticker!.start();
    } else {
      _ticker?.stop();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SpoilerVeilPainter(phase: _phase, color: widget.color),
      ),
    );
  }
}

class _SpoilerVeilPainter extends CustomPainter {
  _SpoilerVeilPainter({required this.phase, required this.color})
    : super(repaint: phase);

  final ValueNotifier<double> phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const int cols = 20;
    const int rows = 5;
    final double dx = size.width / cols;
    final double dy = size.height / rows;
    final double t = phase.value;
    final Paint paint = Paint();

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double seed = (r * 13 + c * 7) * 0.61;
        final double pulse = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(t * 3.0 + seed));
        paint.color = color.withValues(alpha: pulse.clamp(0.18, 0.8));
        final double x = c * dx + dx * (0.35 + 0.3 * math.sin(seed * 1.9));
        final double y = r * dy + dy * (0.35 + 0.3 * math.cos(seed * 1.3));
        canvas.drawCircle(Offset(x, y), 1.6, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SpoilerVeilPainter old) => old.color != color;
}
