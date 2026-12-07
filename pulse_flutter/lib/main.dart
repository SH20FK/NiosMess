import 'package:pulse_flutter/providers/notifications_provider.dart';
import 'package:pulse_flutter/providers/secret_chat_provider.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/services/protocol/nios_protocol_licenses.dart';
import 'package:material_ui/material_ui.dart';
import 'dart:async';
import 'dart:ui';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter/services.dart'
    show SystemChrome, SystemUiMode, SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_io/io.dart';
import 'package:pulse_flutter/core/diagnostics/app_logger.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';
import 'package:pulse_flutter/core/utils/noto_emoji_licenses.dart';
import 'package:pulse_flutter/core/utils/system_utils.dart';
import 'package:pulse_flutter/core/theme/app_theme.dart';
import 'package:pulse_flutter/core/theme/app_text_scaler.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pulse_flutter/core/storage/cache_service.dart';
import 'package:pulse_flutter/core/storage/hive_bootstrap.dart';
import 'package:pulse_flutter/core/storage/hive_to_nios_migrator.dart';
import 'package:pulse_flutter/core/storage/encrypted_message_cache.dart';
import 'package:pulse_flutter/core/storage/chat_media_cache.dart';
import 'package:pulse_flutter/core/storage/nios_core_storage_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:pulse_flutter/core/services/foreground_state_reporter.dart';
import 'package:pulse_flutter/core/services/push_notification_service.dart';
import 'package:pulse_flutter/core/services/background_service.dart';
import 'package:pulse_flutter/core/services/deep_link_service.dart';
import 'package:pulse_flutter/core/services/desktop_window_service.dart';
import 'package:pulse_flutter/firebase_options.dart';
import 'package:pulse_flutter/providers/call_incoming_provider.dart';
import 'package:pulse_flutter/providers/call_push_handler.dart';
import 'package:pulse_flutter/providers/call_session_provider.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/repositories/call_repository.dart';
import 'package:pulse_flutter/services/calls/call_starter.dart';
import 'package:pulse_flutter/widgets/calls/call_overlay.dart';
import 'package:pulse_flutter/screens/calls/incoming_call_overlay.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/widgets/circular_theme_reveal.dart';
import 'package:pulse_flutter/widgets/app_startup_gate.dart';
import 'package:pulse_flutter/features/security/application/app_lock_controller.dart';
import 'package:pulse_flutter/features/security/presentation/app_lock_gate.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_save_failure_listener.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        // Aligns touch sampling with 90/120/144Hz+ VSync to eliminate scroll jitter.
        GestureBinding.instance.resamplingEnabled = true;
        unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      }
      registerNiosProtocolLicenses();
      registerNotoEmojiLicenses();
      final AppLogger logger = AppLogger.instance;
      FlutterError.onError = (FlutterErrorDetails details) {
        logger.flutterError(details);
      };
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        logger.error(error, stack, source: 'platform');
        return true;
      };

      runApp(
        AppStartupGate(
          initialize: _initializeLocalState,
          onError: (error, stack) => logger.error(
            StateError('local_bootstrap_failed:${error.runtimeType}'),
            stack,
            source: 'bootstrap',
          ),
          child: const ProviderScope(child: PulseApp()),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        logger.info('BOOTSTRAP_FIRST_FRAME', source: 'bootstrap');
        if (!kIsWeb && Platform.isAndroid) {
          unawaited(SystemUtils.enableHighRefreshRate());
          final blur =
              UiSettingsNotifier.cachedPrefs?.getBool(
                'ui.privacyBlurInRecents',
              ) ??
              false;
          if (blur) {
            unawaited(SystemUtils.setRecentsPrivacyBlur(true));
          }
          // Sync Android 13+ Per-App Language override if changed in system settings
          unawaited(
            SystemUtils.getAppLocale().then((String? sysLang) async {
              final prefs = UiSettingsNotifier.cachedPrefs;
              if (prefs == null) return;
              final normalized = (sysLang ?? '').trim().toLowerCase();
              final stored = (prefs.getString('ui.localeCode') ?? '')
                  .trim()
                  .toLowerCase();
              if (normalized.isNotEmpty &&
                  (normalized == 'ru' || normalized == 'en') &&
                  normalized != stored) {
                await prefs.setString('ui.localeCode', normalized);
              }
            }),
          );
        }
      });
    },
    (Object error, StackTrace stack) {
      AppLogger.instance.error(error, stack, source: 'zone');
    },
  );
}

Future<void> _initializeLocalState() async {
  final logger = AppLogger.instance;
  // The startup gate has already painted before any platform/storage request.
  if (kIsWeb || Platform.isAndroid || Platform.isIOS) {
    PushNotificationService.prepareDeferredFirebase();
  }
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    PushNotificationService.registerBackgroundHandler();
  }
  late final SharedPreferences sharedPrefs;
  final Future<void> hiveInitFuture = HiveBootstrap.ensureInitialized().catchError(
    (Object error, StackTrace stack) {
      logger.error(error, stack, source: 'bootstrap.hive');
    },
  );
  logger.info('Local storage initialization started', source: 'bootstrap');
  await Future.wait(<Future<void>>[
    hiveInitFuture,
    (() async {
      final storageReady = await NiosCoreStorageService.ensureInitialized();
      logger.info(
        NiosCore.isInitialized
            ? 'nios_core (${NiosCore.runtimeInfo?.target ?? 'unknown'}) ready (storage=${storageReady ? 'rust' : 'fallback'})'
            : 'nios_core unavailable; using Dart fallback',
        source: 'bootstrap.nios_core',
      );
      if (storageReady) {
        await hiveInitFuture;
        final migrated = await HiveToNiosMigrator.migrateIfNeeded();
        if (migrated) {
          logger.info(
            'nios_core storage active (legacy Hive caches skipped)',
            source: 'bootstrap',
          );
          return;
        }
      }

      await hiveInitFuture;
      logger.info('Hive initialized', source: 'bootstrap');
      Future<void> safeInit(String name, Future<void> Function() init) async {
        try {
          await init();
        } catch (error, stack) {
          logger.error(error, stack, source: 'bootstrap.$name');
        }
      }

      await Future.wait(<Future<void>>[
        safeInit('cache', () => const CacheService().ensureInitialized()),
        safeInit('encrypted_cache', EncryptedMessageCache.ensureInitialized),
        safeInit('chat_media_cache', ChatMediaCache.ensureInitialized),
      ]);
      logger.info('Local caches opened', source: 'bootstrap');
    })(),
    SharedPreferences.getInstance().then((SharedPreferences p) {
      sharedPrefs = p;
      logger.info('Preferences loaded', source: 'bootstrap');
    }),
  ]);
  UiSettingsNotifier.cachedPrefs = sharedPrefs;
  AppTimeSettings.initialize();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    BackgroundService.init();
  }
  logger.info('Application started', source: 'bootstrap');
}

class PulseApp extends ConsumerStatefulWidget {
  const PulseApp({super.key});

  @override
  ConsumerState<PulseApp> createState() => _PulseAppState();
}

class _PulseAppState extends ConsumerState<PulseApp> {
  late final AppLifecycleListener _lifecycleListener;
  late final ForegroundStateReporter _foregroundStateReporter;
  String? _lastConfiguredLocale;
  AppTimeZoneMode? _lastTimeZoneMode;
  String? _lastTimeZoneId;
  bool _acceptingNotificationCall = false;

  @override
  void initState() {
    super.initState();
    CircularThemeSwitcher.revealing.addListener(_onThemeReveal);
    _foregroundStateReporter = ForegroundStateReporter(
      ref.read(webSocketClientProvider),
      enabled: !kIsWeb && Platform.isAndroid,
    );
    _foregroundStateReporter.attach(
      accountId: ref.read(authProvider).session?.userId,
    );
    _foregroundStateReporter.onAppLifecycle(
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
    );
    PushNotificationService.onCurrentChatChanged =
        _foregroundStateReporter.onChat;
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        _foregroundStateReporter.onAppLifecycle(true);
        try {
          ref.read(appLockProvider.notifier).onAppResumed();
        } catch (_) {}
        try {
          final socket = ref.read(webSocketClientProvider);
          final wasConnected = socket.isConnected;
          socket.reconnectNow();
          if (wasConnected && ref.read(authProvider).isAuthenticated) {
            ref.read(chatsProvider.notifier).refresh();
          }
        } catch (_) {}
        try {
          if (ref.read(authProvider).isAuthenticated) {
            ref
                .read(authProvider.notifier)
                .syncFcmTokenRegistrationOnResume();
          }
        } catch (_) {}
      },
      onPause: () {
        _foregroundStateReporter.onAppLifecycle(false);
        try {
          ref.read(appLockProvider.notifier).onAppBackgrounded();
        } catch (_) {}
        ref.read(uiSettingsProvider.notifier).flushPersist();
      },
      onHide: () {
        _foregroundStateReporter.onAppLifecycle(false);
        try {
          ref.read(appLockProvider.notifier).onAppBackgrounded();
        } catch (_) {}
      },
      onInactive: () {
        _foregroundStateReporter.onAppLifecycle(false);
        try {
          ref.read(appLockProvider.notifier).onAppBackgrounded();
        } catch (_) {}
      },
      onDetach: () {
        ref.read(uiSettingsProvider.notifier).flushPersist();
      },
    );

    PushNotificationService.onCallAccepted = (Map<String, dynamic> data) async {
      if (_acceptingNotificationCall ||
          (ref.read(callSessionProvider)?.isActive ?? false)) {
        return;
      }
      final int? chatId = int.tryParse(data['chat_id']?.toString() ?? '');
      final int? callId = int.tryParse(
        data['call_id']?.toString() ?? data['message_id']?.toString() ?? '',
      );
      final String? roomId = data['room_id']?.toString();
      final bool isVideo =
          data['is_video'] == true ||
          data['is_video'] == 'true' ||
          data['is_video'] == 1 ||
          data['is_video'] == '1';
      final String? callerName = data['caller_nickname']?.toString();

      if (chatId != null && callId != null && roomId != null) {
        _acceptingNotificationCall = true;
        ref.read(incomingCallProvider.notifier).set(null);
        try {
          await startIncomingCall(
            ref: ref,
            chatId: chatId,
            callId: callId,
            roomId: roomId,
            isVideo: isVideo,
            peerName: callerName,
          );
          if (mounted && (ref.read(callSessionProvider)?.isActive ?? false)) {
            AppRouter.navigatorKey.currentContext?.push('/call/$callId');
          }
        } catch (_) {
          final context = AppRouter.navigatorKey.currentContext;
          if (mounted && context != null && context.mounted) {
            AppToast.showError(
              context,
              context.l10n.callFailureMessage('connection_failed'),
            );
          }
        } finally {
          _acceptingNotificationCall = false;
        }
      }
    };

    PushNotificationService.onCallDeclined = (Map<String, dynamic> data) {
      final int? chatId = int.tryParse(data['chat_id']?.toString() ?? '');
      final String? roomId = data['room_id']?.toString();
      final int? callId = int.tryParse(
        data['call_id']?.toString() ?? data['message_id']?.toString() ?? '',
      );
      if (chatId != null && roomId != null) {
        ref.read(incomingCallProvider.notifier).set(null);
        unawaited(
          ref
              .read(callRepositoryProvider)
              .decline(chatId: chatId, roomId: roomId, messageId: callId ?? 0),
        );
      }
    };

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_initializeDeferredServices());
    });
  }

  Future<void> _initializeDeferredServices() async {
    Future<void> guarded(String source, Future<void> Function() action) async {
      try {
        await action();
      } catch (error, stack) {
        AppLogger.instance.error(error, stack, source: source);
      }
    }

    await Future.wait(<Future<void>>[
      if (!kIsWeb) guarded('deep_links', DeepLinkService.init),
      if (DesktopWindowService.isDesktop)
        guarded('desktop_window', DesktopWindowService.instance.initialize),
      if (kIsWeb || Platform.isAndroid || Platform.isIOS)
        guarded('firebase', () async {
          try {
            await Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform,
            );
          } finally {
            // Auth's token request and the shell's permission UX may already
            // be waiting. Release both even on failure so their normal error
            // handling can run instead of leaving startup futures pending.
            PushNotificationService.finishDeferredFirebase();
          }
          await PushNotificationService.init();
          if (!mounted) return;
          if (!ref.read(authProvider).hydrated) {
            final hydrated = Completer<void>();
            final subscription = ref.listenManual(
              authProvider.select((state) => state.hydrated),
              (_, ready) {
                if (ready && !hydrated.isCompleted) hydrated.complete();
              },
              fireImmediately: true,
            );
            await hydrated.future;
            subscription.close();
          }
          if (!mounted) return;
          // The first frame may have passed before getInitialMessage completes.
          // Consume it only now, after router/call listeners have mounted.
          ref.read(callPushHandlerProvider);
          PushNotificationService.checkAndHandlePendingNotification();
          if (ref.read(authProvider).isAuthenticated) {
            await ref.read(authProvider.notifier).refreshFcmTokenRegistration();
          }
        }),
    ]);
  }

  @override
  void dispose() {
    CircularThemeSwitcher.revealing.removeListener(_onThemeReveal);
    PushNotificationService.onCallAccepted = null;
    PushNotificationService.onCallDeclined = null;
    PushNotificationService.onCurrentChatChanged = null;
    _foregroundStateReporter.dispose();
    _lifecycleListener.dispose();
    super.dispose();
  }

  void _onThemeReveal() {
    if (mounted) setState(() {});
  }

  void _syncTimeSettings(
    String effectiveLocaleCode,
    AppTimeZoneMode timeZoneMode,
    String? timeZoneId,
  ) {
    if (_lastConfiguredLocale != effectiveLocaleCode ||
        _lastTimeZoneMode != timeZoneMode ||
        _lastTimeZoneId != timeZoneId) {
      _lastConfiguredLocale = effectiveLocaleCode;
      _lastTimeZoneMode = timeZoneMode;
      _lastTimeZoneId = timeZoneId;
      AppTimeSettings.configure(
        localeCode: effectiveLocaleCode,
        timeZoneMode: timeZoneMode,
        timeZoneId: timeZoneId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider.select((state) => state.session?.userId), (_, id) {
      _foregroundStateReporter.attach(accountId: id);
    });
    final ThemeMode themeMode = ref.watch(
      uiSettingsProvider.select((s) => s.themeMode),
    );
    final String? localeCode = ref.watch(
      uiSettingsProvider.select((s) => s.localeCode),
    );
    final AppTimeZoneMode timeZoneMode = ref.watch(
      uiSettingsProvider.select((s) => s.timeZoneMode),
    );
    final String? timeZoneId = ref.watch(
      uiSettingsProvider.select((s) => s.timeZoneId),
    );
    final AppFontScale fontScale = ref.watch(
      uiSettingsProvider.select((s) => s.fontScale),
    );
    final VisualThemeSettings visualTheme = ref.watch(
      uiSettingsProvider.select((s) => s.visualTheme),
    );
    final GoRouter router = ref.watch(appRouterProvider);
    final String systemLanguageCode =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final String normalized = (localeCode ?? '').trim().toLowerCase();
    final String effectiveLocaleCode =
        (normalized == 'ru' || normalized == 'en')
        ? normalized
        : systemLanguageCode.toLowerCase().startsWith('ru')
        ? 'ru'
        : 'en';
    final Locale? appLocale = localeCode == null
        ? null
        : Locale(effectiveLocaleCode);

    _syncTimeSettings(effectiveLocaleCode, timeZoneMode, timeZoneId);

    return DynamicColorBuilder(
      // dynamic_color 1.x is still on package:flutter/material.dart, so the
      // builder types come from there; only the seed Color (a dart:ui type)
      // crosses into our material_ui theme.
      builder: (lightDynamic, darkDynamic) {
        final bool isHighContrast = WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .highContrast;
        final double contrastLevel = isHighContrast ? 1.0 : 0.0;
        return MaterialApp.router(
          title: 'NiosMess',
          // Under a circular reveal the theme switches at once: the snapshot
          // of the old theme already carries the transition.
          themeAnimationDuration:
              CircularThemeSwitcher.revealing.value ||
                  WidgetsBinding
                      .instance
                      .platformDispatcher
                      .accessibilityFeatures
                      .disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 580),
          themeAnimationCurve: M3SpringCurves.expressiveStandard,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: appLocale,
          theme: AppTheme.themed(
            visualTheme,
            Brightness.light,
            dynamicSeed: lightDynamic?.primary,
            contrastLevel: contrastLevel,
          ),
          darkTheme: AppTheme.themed(
            visualTheme,
            Brightness.dark,
            dynamicSeed: darkDynamic?.primary,
            contrastLevel: contrastLevel,
          ),
          themeMode: themeMode,
          routerConfig: router,
          builder: (BuildContext context, Widget? child) {
            return CircularThemeSwitcher(
              child: Builder(
                builder: (BuildContext innerContext) {
                  final Widget appTree = AppLockGate(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const _RuntimeCoordinatorsKeepAlive(),
                        SizedBox.expand(
                          child: SettingsSaveFailureListener(
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                        Consumer(
                          builder: (BuildContext context, WidgetRef ref, _) =>
                              ref.watch(incomingCallProvider) == null
                              ? const SizedBox.shrink()
                              : const IncomingCallOverlay(),
                        ),
                        const CallOverlay(),
                      ],
                    ),
                  );
                  final isDark =
                      Theme.of(innerContext).brightness == Brightness.dark;
                  final overlayStyle = SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: isDark
                        ? Brightness.light
                        : Brightness.dark,
                    statusBarBrightness: isDark
                        ? Brightness.dark
                        : Brightness.light,
                    systemNavigationBarColor: Colors.transparent,
                    systemNavigationBarDividerColor: Colors.transparent,
                    systemNavigationBarIconBrightness: isDark
                        ? Brightness.light
                        : Brightness.dark,
                    systemNavigationBarContrastEnforced: false,
                  );
                  final styledTree = AnnotatedRegion<SystemUiOverlayStyle>(
                    value: overlayStyle,
                    child: appTree,
                  );
                  if ((fontScale.scale - 1.0).abs() < 0.001) {
                    return styledTree;
                  }
                  final mediaQuery = MediaQuery.of(innerContext).copyWith(
                    // The system text size is honoured and multiplied by the
                    // in-app setting, within the range layouts are tested in.
                    textScaler: AppTextScaler(
                      system: MediaQuery.textScalerOf(innerContext),
                      appScale: fontScale.scale,
                    ),
                  );
                  return MediaQuery(data: mediaQuery, child: styledTree);
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _RuntimeCoordinatorsKeepAlive extends ConsumerWidget {
  const _RuntimeCoordinatorsKeepAlive();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(callPushHandlerProvider);
    ref.watch(notificationsProvider);
    ref.watch(secretChatCoordinatorProvider);
    return const SizedBox.shrink();
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (kIsWeb) {
      return const ClampingScrollPhysics(
        parent: RangeMaintainingScrollPhysics(),
      );
    }
    final TargetPlatform platform = Theme.of(context).platform;
    switch (platform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return const ClampingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        );
    }
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (kIsWeb && details.controller != null) {
      return RawScrollbar(
        controller: details.controller,
        thumbVisibility: false,
        thickness: 5,
        radius: const Radius.circular(3),
        fadeDuration: const Duration(milliseconds: 300),
        timeToFade: const Duration(milliseconds: 900),
        child: child,
      );
    }
    return child;
  }
}
