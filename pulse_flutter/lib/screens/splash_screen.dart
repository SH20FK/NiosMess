import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/session_provider.dart';
import 'package:pulse_flutter/widgets/app_logo_mark.dart';
import 'package:pulse_flutter/widgets/m3_organic_background.dart';
import 'package:pulse_flutter/widgets/motion/m3_entrance.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasError = false;
  bool _showLoader = false;
  Timer? _loaderDelayTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startFlow());
  }

  @override
  void dispose() {
    _loaderDelayTimer?.cancel();
    super.dispose();
  }

  void _scheduleLoaderReveal() {
    _loaderDelayTimer?.cancel();
    _showLoader = false;
    // M3E Wait-Time Rule: stay silent on instant (< 220ms) cached launches.
    _loaderDelayTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted || _hasError) return;
      setState(() => _showLoader = true);
    });
  }

  Future<void> _startFlow() async {
    if (!mounted) return;
    setState(() {
      _hasError = false;
      _showLoader = false;
    });
    _scheduleLoaderReveal();

    try {
      await Future.wait(<Future<void>>[
        ref.read(sessionProvider.notifier).ensureLoaded(),
        ref.read(authProvider.notifier).ensureLoaded(),
      ]);
      _loaderDelayTimer?.cancel();
      if (!mounted) return;

      // A deep-link redirect may already have replaced the startup route.
      if (GoRouter.of(context).routeInformationProvider.value.uri.path != '/') {
        return;
      }

      // 1. Authenticated users always proceed directly to main chats.
      final AuthState auth = ref.read(authProvider);
      if (auth.isAuthenticated) {
        context.go('/main/chats');
        return;
      }

      // 2. Unauthenticated first-time users proceed to onboarding.
      final SessionState session = ref.read(sessionProvider);
      if (!session.onboardingCompleted) {
        context.go('/onboarding');
        return;
      }

      // 3. Returning unauthenticated users proceed to login.
      context.go('/login');
    } catch (_) {
      _loaderDelayTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _showLoader = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return M3OrganicBackground(
      useLiveCanvas: true,
      canvasErrorMood: _hasError,
      showBackButton: false,
      showThemeToggle: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Unified hero logo matching AppStartupGate 1:1 with zero jump.
                const Hero(
                  tag: 'app_brand_logo',
                  child: AppLogoMark(size: 88),
                ),
                const SizedBox(height: 20),

                Text(
                  context.l10n.appName,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),

                Text(
                  context.l10n.splashTagline,
                  style: textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                if (_hasError)
                  Semantics(
                    liveRegion: true,
                    child: Material(
                      color: scheme.errorContainer,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: scheme.onErrorContainer,
                              size: 28,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.l10n.splashInitError,
                              style: textTheme.titleMedium?.copyWith(
                                color: scheme.onErrorContainer,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.l10n.splashInitErrorSubtitle,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onErrorContainer,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: () {
                                HapticService.selection();
                                _startFlow();
                              },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppShape.field,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(context.l10n.commonRetry),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ).entrance()
                else if (_showLoader)
                  AppLoadingIndicator(
                    size: 28,
                    color: scheme.primary,
                  ).entrance()
                else
                  const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
