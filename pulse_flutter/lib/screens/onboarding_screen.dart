import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_m3shapes/flutter_m3shapes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/platform/client_capabilities.dart';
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
import 'package:pulse_flutter/widgets/motion/m3_entrance.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final GlobalKey _stagePageKey = GlobalKey();
  late final PageController _pageController;
  int _index = 0;

  // Language & TimeZone state
  String? _selectedLanguageCode;
  AppTimeZoneMode _timeZoneMode = AppTimeZoneMode.auto;
  String _selectedTimeZoneId = 'Europe/Moscow';
  late String _deviceTzName;
  late String _deviceOffsetLabel;

  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  static const int _totalSlides = 4;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();

    final UiSettingsState settings = ref.read(uiSettingsProvider);
    _selectedLanguageCode = settings.localeCode;
    _timeZoneMode = settings.timeZoneMode;

    final DateTime deviceNow = DateTime.now();
    _deviceTzName = deviceNow.timeZoneName;
    final Duration offset = deviceNow.timeZoneOffset;
    _deviceOffsetLabel =
        '${offset.isNegative ? '-' : '+'}${offset.inHours.abs().toString().padLeft(2, '0')}:${(offset.inMinutes.abs() % 60).toString().padLeft(2, '0')}';

    if (settings.timeZoneId != null) {
      _selectedTimeZoneId = settings.timeZoneId!;
    } else {
      _selectedTimeZoneId = _findClosestZone(deviceNow.timeZoneOffset);
    }
  }

  String _findClosestZone(Duration deviceOffset) {
    for (final AppTimeZoneOption option in appTimeZoneOptions) {
      if (option.id.toLowerCase().contains(_deviceTzName.toLowerCase())) {
        return option.id;
      }
    }
    return 'Europe/Moscow';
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
    _pageController.dispose();
    super.dispose();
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

  void _handleSkip() {
    HapticService.selection();
    if (_index < 3) {
      if (context.reduceMotion) {
        _pageController.jumpToPage(3);
        return;
      }
      _pageController.animateToPage(
        3,
        duration: M3Durations.medium4,
        curve: M3SpringCurves.spatialDefault,
      );
    } else {
      _handleGetStarted();
    }
  }

  void _handleBack() {
    HapticService.selection();
    if (_index > 0) {
      if (context.reduceMotion) {
        _pageController.jumpToPage(_index - 1);
        return;
      }
      _pageController.previousPage(
        duration: M3Durations.medium3,
        curve: M3SpringCurves.spatialDefault,
      );
    }
  }

  void _handleNext() {
    HapticService.selection();
    if (_index < 3) {
      if (context.reduceMotion) {
        _pageController.jumpToPage(_index + 1);
        return;
      }
      _pageController.nextPage(
        duration: M3Durations.medium3,
        curve: M3SpringCurves.spatialDefault,
      );
    } else {
      _handleGetStarted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isWeb = ref.watch(clientCapabilitiesProvider).isWeb;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final bool reduceMotion = context.reduceMotion;

    return M3OrganicBackground(
      contentMaxWidth: isWeb ? 1040 : 520,
      showBackButton: false,
      showThemeToggle: true,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isWeb ? 1040 : 480,
              maxHeight: isWeb ? 820 : double.infinity,
            ),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool bounded = constraints.hasBoundedHeight;
                final bool isWide =
                    isWeb &&
                    bounded &&
                    constraints.maxWidth >= 840 &&
                    constraints.maxHeight >= 520;

                final Widget brandHeader = _buildBrandHeader(
                  scheme: scheme,
                  large: isWide,
                );

                final Widget stageCard = Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerLow,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(32),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.32),
                          width: 1,
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: PageView.builder(
                        key: _stagePageKey,
                        controller: _pageController,
                        onPageChanged: (int index) {
                          if (ref.read(uiSettingsProvider).haptics) {
                            HapticService.tap();
                          }
                          setState(() => _index = index);
                          _startClockTimerIfNeeded();
                        },
                        itemCount: _totalSlides,
                        itemBuilder: (BuildContext context, int index) {
                          return _AnimatedSlideTransition(
                            pageController: _pageController,
                            pageIndex: index,
                            child: index == 3
                                ? _buildRegionAndLanguageSlide(
                                    scheme,
                                    textTheme,
                                  )
                                : _buildFeatureLottieSlide(
                                    index,
                                    scheme,
                                    textTheme,
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                );

                final Widget indicatorRow = _ScrollDrivenPillIndicator(
                  pageController: _pageController,
                  currentIndex: _index,
                  count: _totalSlides,
                  scheme: scheme,
                  onSelect: (int dotIndex) {
                    HapticService.selection();
                    if (reduceMotion) {
                      _pageController.jumpToPage(dotIndex);
                    } else {
                      _pageController.animateToPage(
                        dotIndex,
                        duration: M3Durations.medium2,
                        curve: M3SpringCurves.spatialDefault,
                      );
                    }
                  },
                );

                final Widget bottomActionGroup = Padding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: bottomInset > 0 ? bottomInset + 8 : 20,
                  ),
                  child: _buildExpressiveButtonGroup(
                    scheme: scheme,
                    textTheme: textTheme,
                    reduceMotion: reduceMotion,
                  ),
                );

                if (isWide) {
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Row(
                      children: [
                        Expanded(flex: 4, child: brandHeader),
                        const SizedBox(width: 24),
                        Expanded(
                          flex: 6,
                          child: Column(
                            children: [
                              Expanded(child: stageCard),
                              const SizedBox(height: 16),
                              indicatorRow,
                              const SizedBox(height: 12),
                              bottomActionGroup,
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (bounded) {
                  return Column(
                    children: [
                      const SizedBox(height: 12),
                      brandHeader,
                      const SizedBox(height: 20),
                      Expanded(child: stageCard),
                      const SizedBox(height: 12),
                      indicatorRow,
                      const SizedBox(height: 8),
                      bottomActionGroup,
                    ],
                  );
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 16),
                    brandHeader,
                    const SizedBox(height: 20),
                    SizedBox(height: 430, child: stageCard),
                    const SizedBox(height: 12),
                    indicatorRow,
                    const SizedBox(height: 8),
                    bottomActionGroup,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader({
    required ColorScheme scheme,
    required bool large,
  }) {
    if (large) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Hero(
            tag: 'app_brand_logo',
            child: const MorphingBrandMark(size: 84),
          ).entrance(scaleFrom: 0.85),
          const SizedBox(height: 18),
          Text(
            context.l10n.appName,
            style: TextStyle(
              fontFamily: AppFonts.headline,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
              color: scheme.onSurface,
            ),
          ).entrance(delay: const Duration(milliseconds: 90)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              context.l10n.loginSlogan,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.body,
                fontSize: 15,
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ).entrance(delay: const Duration(milliseconds: 140)),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Hero(
          tag: 'app_brand_logo',
          child: const MorphingBrandMark(size: 64),
        ).entrance(scaleFrom: 0.85),
        const SizedBox(height: 10),
        Text(
          context.l10n.appName,
          style: TextStyle(
            fontFamily: AppFonts.headline,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: scheme.onSurface,
          ),
        ).entrance(delay: const Duration(milliseconds: 90)),
      ],
    );
  }

  Widget _buildExpressiveButtonGroup({
    required ColorScheme scheme,
    required TextTheme textTheme,
    required bool reduceMotion,
  }) {
    final bool isLast = _index == 3;

    return Row(
      children: [
        if (!isLast) ...[
          Flexible(
            fit: FlexFit.loose,
            child: _MorphingActionButton(
              label: context.l10n.commonSkip,
              onTap: _handleSkip,
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurfaceVariant,
              isPrimary: false,
              reduceMotion: reduceMotion,
            ),
          ),
          const SizedBox(width: 10),
        ] else ...[
          _MorphingIconActionButton(
            icon: Icons.arrow_back_rounded,
            tooltip: context.l10n.commonBack,
            onTap: _handleBack,
            backgroundColor: scheme.surfaceContainerHigh,
            foregroundColor: scheme.onSurface,
            reduceMotion: reduceMotion,
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: _MorphingActionButton(
            label: isLast
                ? context.l10n.setupStartMessaging
                : context.l10n.commonContinue,
            trailingIcon: Icons.arrow_forward_rounded,
            onTap: _handleNext,
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            isPrimary: true,
            reduceMotion: reduceMotion,
          ),
        ),
      ],
    );
  }

  Widget _buildFeatureLottieSlide(
    int index,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    late final String title;
    late final String description;
    late final Shapes pedestalShape;
    late final Widget illustration;

    switch (index) {
      case 0:
        title = context.l10n.onboardingSlide1Title;
        description = context.l10n.onboardingSlide1Desc;
        pedestalShape = Shapes.c9_sided_cookie;
        illustration = Lottie.asset(
          'assets/lottie/onboarding_calls.json',
          width: 140,
          height: 140,
          fit: BoxFit.contain,
          repeat: true,
          animate: !context.reduceMotion,
          delegates: LottieDelegates(
            values: <ValueDelegate<dynamic>>[
              ValueDelegate.color(
                const <String>['Background Circle', '**'],
                value: scheme.primary,
              ),
              ValueDelegate.color(
                const <String>['Call Icon', '**'],
                value: scheme.onPrimary,
              ),
              ValueDelegate.strokeColor(
                const <String>['**'],
                value: scheme.primary,
              ),
            ],
          ),
          frameRate: FrameRate.max,
          errorBuilder: (context, error, stackTrace) => Icon(
            Icons.call_rounded,
            size: 52,
            color: scheme.primary,
          ),
        );
        break;
      case 1:
        title = context.l10n.onboardingSlide2Title;
        description = context.l10n.onboardingSlide2Desc;
        pedestalShape = Shapes.l4_leaf_clover;
        illustration = _AnimatedChatEmblem(scheme: scheme);
        break;
      case 2:
      default:
        title = context.l10n.onboardingSlide3Title;
        description = context.l10n.onboardingSlide3Desc;
        pedestalShape = Shapes.sunny;
        illustration = _AnimatedRhythmEmblem(scheme: scheme);
        break;
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: M3Container(
                pedestalShape,
                width: 180,
                height: 180,
                color: scheme.primaryContainer.withValues(alpha: 0.48),
                child: Center(child: illustration),
              ),
            ),
            const SizedBox(height: 28),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.headline,
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Text(
                description,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegionAndLanguageSlide(ColorScheme scheme, TextTheme textTheme) {
    final List<({String? code, String name})> langOptions = [
      (code: null, name: context.l10n.auditSystemLanguage),
      (code: 'en', name: context.l10n.languageEnglish),
      (code: 'ru', name: context.l10n.languageRussian),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: M3Container(
                Shapes.c9_sided_cookie,
                width: 68,
                height: 68,
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                child: Center(
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.translate_rounded,
                      size: 22,
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.setupLanguageTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.headline,
                fontSize: 24,
                height: 1.15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.setupTimezoneUseDevice,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),

            // Official M3 Expressive Connected Button Group (24dp outer / 6dp inner, morphs to full pill when selected)
            Row(
              key: const ValueKey('onboarding-language'),
              children: List.generate(langOptions.length, (int i) {
                final ({String? code, String name}) lang = langOptions[i];
                final bool selected = _selectedLanguageCode == lang.code;
                final bool isFirst = i == 0;
                final bool isLast = i == langOptions.length - 1;

                final BorderRadius unselectedRadius = BorderRadius.horizontal(
                  left: Radius.circular(isFirst ? 24 : 6),
                  right: Radius.circular(isLast ? 24 : 6),
                );
                final BorderRadius radius = selected
                    ? BorderRadius.circular(24)
                    : unselectedRadius;

                return Expanded(
                  flex: selected ? 12 : 10,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: isFirst ? 0 : 2,
                      right: isLast ? 0 : 2,
                    ),
                    child: AnimatedContainer(
                      duration: context.reduceMotion
                          ? Duration.zero
                          : M3Durations.short4,
                      curve: M3SpringCurves.spatialFast,
                      height: 48,
                      decoration: ShapeDecoration(
                        color: selected
                            ? scheme.primary
                            : scheme.surfaceContainerHigh,
                        shape: RoundedSuperellipseBorder(borderRadius: radius),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: radius,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _selectedLanguageCode = lang.code);
                            ref
                                .read(uiSettingsProvider.notifier)
                                .setLocaleCode(lang.code);
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                lang.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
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
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            // Official M3E Contained Asymmetric List (20dp outer / 4dp inner, 2dp gap)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildAsymmetricTimeZoneTile(
                  scheme: scheme,
                  textTheme: textTheme,
                  selected: _timeZoneMode == AppTimeZoneMode.auto,
                  isTop: true,
                  icon: Icons.schedule_rounded,
                  iconColor: scheme.primary,
                  title: context.l10n.commonAutomatic,
                  subtitle: '$_deviceTzName (UTC$_deviceOffsetLabel)',
                  trailingIcon: _timeZoneMode == AppTimeZoneMode.auto
                      ? Icons.check_circle_rounded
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
                  icon: Icons.public_rounded,
                  iconColor: scheme.secondary,
                  title: context.l10n.commonManual,
                  subtitle: _selectedTimeZoneId,
                  trailingIcon: _timeZoneMode == AppTimeZoneMode.manual
                      ? Icons.check_circle_rounded
                      : Icons.chevron_right_rounded,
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
            const SizedBox(height: 12),

            // Live Tabular Time Readout
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: ShapeDecoration(
                color: scheme.surfaceContainer,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${context.l10n.languageRegionCurrentTime}: ',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      formatFullDateTime(_now),
                      style: AppTypography.tabular(
                        textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ) ??
                            const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAsymmetricTimeZoneTile({
    required ColorScheme scheme,
    required TextTheme textTheme,
    required bool selected,
    required bool isTop,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required IconData? trailingIcon,
    required VoidCallback onTap,
  }) {
    final BorderRadius borderRadius = BorderRadius.vertical(
      top: Radius.circular(isTop ? 20 : 4),
      bottom: Radius.circular(isTop ? 4 : 20),
    );

    return AnimatedContainer(
      duration: context.reduceMotion ? Duration.zero : M3Durations.short4,
      curve: M3SpringCurves.effectsDefault,
      decoration: ShapeDecoration(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? scheme.onPrimaryContainer : iconColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? scheme.onPrimaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: selected
                              ? scheme.onPrimaryContainer.withValues(
                                  alpha: 0.76,
                                )
                              : scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (trailingIcon != null)
                  Icon(
                    trailingIcon,
                    size: 20,
                    color: selected
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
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
                  children: [
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: context.l10n.languageRegionSearchTimeZones,
                        prefixIcon: const Icon(Icons.search_rounded),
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
                            borderRadius: AppRadii.mdRadius,
                            child: InkWell(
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
                              borderRadius: AppRadii.mdRadius,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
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
                                    if (selected) ...[
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.check_circle_rounded,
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

// ── Scroll-Driven Slide Scale & Opacity ──

class _AnimatedSlideTransition extends StatelessWidget {
  const _AnimatedSlideTransition({
    required this.pageController,
    required this.pageIndex,
    required this.child,
  });

  final PageController pageController;
  final int pageIndex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;

    return AnimatedBuilder(
      animation: pageController,
      child: child,
      builder: (BuildContext context, Widget? staticChild) {
        double delta = 0;
        if (pageController.hasClients &&
            pageController.position.haveDimensions) {
          final double page =
              pageController.page ?? pageController.initialPage.toDouble();
          delta = (page - pageIndex).abs().clamp(0.0, 1.0);
        }
        final double scale = 1.0 - (delta * 0.06);
        final double opacity = (1.0 - (delta * 0.35)).clamp(0.0, 1.0);

        return Opacity(
          opacity: opacity,
          child: Transform.scale(scale: scale, child: staticChild),
        );
      },
    );
  }
}

// ── Scroll-Driven Continuous M3E Pill Indicator ──

class _ScrollDrivenPillIndicator extends StatelessWidget {
  const _ScrollDrivenPillIndicator({
    required this.pageController,
    required this.currentIndex,
    required this.count,
    required this.scheme,
    required this.onSelect,
  });

  final PageController pageController;
  final int currentIndex;
  final int count;
  final ColorScheme scheme;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pageController,
      builder: (BuildContext context, Widget? _) {
        final double page =
            pageController.hasClients &&
                pageController.positions.length == 1 &&
                pageController.position.haveDimensions
            ? (pageController.page ?? currentIndex.toDouble())
            : currentIndex.toDouble();

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(count, (int dotIndex) {
            final double dist = (page - dotIndex).abs().clamp(0.0, 1.0);
            final double activeT = 1.0 - dist;
            final double width = 8.0 + (22.0 * activeT);
            final Color color =
                Color.lerp(
                  scheme.surfaceContainerHighest,
                  scheme.primary,
                  activeT,
                ) ??
                scheme.primary;

            return Semantics(
              button: true,
              selected: dotIndex == currentIndex,
              label: '${dotIndex + 1} / $count',
              onTap: () => onSelect(dotIndex),
              excludeSemantics: true,
              child: TextButton(
                onPressed: () => onSelect(dotIndex),
                key: ValueKey('onboarding-step-$dotIndex'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: Container(
                  width: width,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: AppRadii.fullRadius,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// ── M3 Expressive Press-Morphing Action Buttons ──

class _MorphingActionButton extends StatefulWidget {
  const _MorphingActionButton({
    required this.label,
    required this.onTap,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.isPrimary,
    required this.reduceMotion,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback onTap;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool isPrimary;
  final bool reduceMotion;
  final IconData? trailingIcon;

  @override
  State<_MorphingActionButton> createState() => _MorphingActionButtonState();
}

class _MorphingActionButtonState extends State<_MorphingActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(_pressed ? 16 : 28);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !widget.reduceMotion ? 0.97 : 1.0,
        duration: widget.reduceMotion
            ? Duration.zero
            : M3Durations.short3,
        curve: M3SpringCurves.spatialFast,
        child: AnimatedContainer(
          duration: widget.reduceMotion
              ? Duration.zero
              : M3Durations.short3,
          curve: M3SpringCurves.spatialFast,
          height: 56,
          decoration: ShapeDecoration(
            color: widget.backgroundColor,
            shape: RoundedSuperellipseBorder(borderRadius: radius),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: radius,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.isPrimary ? 24 : 22,
                ),
                child: Row(
                  mainAxisSize: widget.isPrimary
                      ? MainAxisSize.max
                      : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: widget.reduceMotion
                            ? Duration.zero
                            : M3Durations.short3,
                        switchInCurve: M3SpringCurves.effectsDefault,
                        switchOutCurve: M3SpringCurves.effectsFast,
                        child: Text(
                          widget.label,
                          key: ValueKey(widget.label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppFonts.ui,
                            fontSize: 16,
                            fontWeight: widget.isPrimary
                                ? FontWeight.w700
                                : FontWeight.w600,
                            letterSpacing: -0.1,
                            color: widget.foregroundColor,
                          ),
                        ),
                      ),
                    ),
                    if (widget.trailingIcon != null) ...[
                      const SizedBox(width: 8),
                      Icon(
                        widget.trailingIcon,
                        size: 20,
                        color: widget.foregroundColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MorphingIconActionButton extends StatefulWidget {
  const _MorphingIconActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.reduceMotion,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool reduceMotion;

  @override
  State<_MorphingIconActionButton> createState() =>
      _MorphingIconActionButtonState();
}

class _MorphingIconActionButtonState extends State<_MorphingIconActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(_pressed ? 16 : 28);

    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed && !widget.reduceMotion ? 0.94 : 1.0,
          duration: widget.reduceMotion
              ? Duration.zero
              : M3Durations.short3,
          curve: M3SpringCurves.spatialFast,
          child: AnimatedContainer(
            duration: widget.reduceMotion
                ? Duration.zero
                : M3Durations.short3,
            curve: M3SpringCurves.spatialFast,
            width: 56,
            height: 56,
            decoration: ShapeDecoration(
              color: widget.backgroundColor,
              shape: RoundedSuperellipseBorder(borderRadius: radius),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: radius,
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: 22,
                    color: widget.foregroundColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Cohesive M3E Monotone Animated Emblems (matching Slide 0 Call Lottie) ──

class _AnimatedChatEmblem extends StatefulWidget {
  const _AnimatedChatEmblem({required this.scheme});

  final ColorScheme scheme;

  @override
  State<_AnimatedChatEmblem> createState() => _AnimatedChatEmblemState();
}

class _AnimatedChatEmblemState extends State<_AnimatedChatEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      if (_ctrl.isAnimating) _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = widget.scheme.primary;
    final Color onPrimary = widget.scheme.onPrimary;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext context, Widget? _) {
        final double t = context.reduceMotion
            ? 0.5
            : Curves.easeInOutSine.transform(_ctrl.value);

        return SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Subtle outer breathing ring
              Transform.scale(
                scale: 0.92 + 0.10 * t,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: primary.withValues(alpha: 0.28 - 0.12 * t),
                      width: 2,
                    ),
                  ),
                ),
              ),
              // Incoming compact pill bubble (top-left)
              Positioned(
                top: 22 - 3 * t,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.22),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(14),
                      topRight: Radius.circular(14),
                      bottomRight: Radius.circular(14),
                      bottomLeft: Radius.circular(4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 4,
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: AppRadii.fullRadius,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Primary focal circle with forum icon
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.forum_rounded,
                  size: 32,
                  color: onPrimary,
                ),
              ),
              // Outgoing check badge (bottom-right)
              Positioned(
                bottom: 20 - 3 * (1 - t),
                right: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: onPrimary,
                    borderRadius: AppRadii.fullRadius,
                  ),
                  child: Icon(
                    Icons.done_all_rounded,
                    size: 14,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedRhythmEmblem extends StatefulWidget {
  const _AnimatedRhythmEmblem({required this.scheme});

  final ColorScheme scheme;

  @override
  State<_AnimatedRhythmEmblem> createState() => _AnimatedRhythmEmblemState();
}

class _AnimatedRhythmEmblemState extends State<_AnimatedRhythmEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      if (_ctrl.isAnimating) _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = widget.scheme.primary;
    final Color onPrimary = widget.scheme.onPrimary;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext context, Widget? _) {
        final double phase = context.reduceMotion ? 0.25 : _ctrl.value;
        final double pulse = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);
        final double radius = 20.0 + 14.0 * pulse;

        return SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Expanding ripple ring
              Transform.scale(
                scale: 0.78 + 0.36 * phase,
                child: Opacity(
                  opacity: (1.0 - phase) * 0.45,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: primary, width: 2.2),
                    ),
                  ),
                ),
              ),
              // Morphing superellipse-to-circle core
              Container(
                width: 68,
                height: 68,
                decoration: ShapeDecoration(
                  color: primary,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                ),
                child: Icon(
                  Icons.bolt_rounded,
                  size: 36,
                  color: onPrimary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
