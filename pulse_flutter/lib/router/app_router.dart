import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/screens/feed_post_screen.dart';
import 'package:pulse_flutter/router/web_settings_location.dart';
import 'package:pulse_flutter/core/services/incoming_app_route.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/screens/chat_detail_screen.dart';
import 'package:pulse_flutter/screens/chat_manage_screen.dart';
import 'package:pulse_flutter/screens/chat_members_screen.dart';
import 'package:pulse_flutter/screens/contacts_screen.dart';
import 'package:pulse_flutter/screens/e2ee_settings_screen.dart';
import 'package:pulse_flutter/screens/join_chat_screen.dart';
import 'package:pulse_flutter/screens/login_screen.dart';
import 'package:pulse_flutter/screens/main_shell_screen.dart';
import 'package:pulse_flutter/screens/niosgram_saved_screen.dart';
import 'package:pulse_flutter/screens/niosgram_video_screen.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart'
    show ChatFoldersScreen, GroupTopicsScreen;
import 'package:pulse_flutter/widgets/quick_camera_capture_screen.dart';
import 'package:pulse_flutter/screens/media_viewer_screen.dart';
import 'package:pulse_flutter/screens/create_post_screen.dart';
import 'package:pulse_flutter/screens/dev/extended_image_demo_screen.dart';
import 'package:pulse_flutter/screens/group_profile_screen.dart';
import 'package:pulse_flutter/screens/onboarding_screen.dart';
import 'package:pulse_flutter/screens/post_comments_screen.dart';
import 'package:pulse_flutter/screens/public_profile_screen.dart';
import 'package:pulse_flutter/screens/sticker_set_screen.dart';
import 'package:pulse_flutter/screens/settings_plus_screen.dart';
import 'package:pulse_flutter/screens/plus_activation_screen.dart';
import 'package:pulse_flutter/screens/sessions_screen.dart';
import 'package:pulse_flutter/screens/settings_account_screen.dart';
import 'package:pulse_flutter/screens/settings_password_screen.dart';
import 'package:pulse_flutter/features/account_deletion/presentation/account_deletion_screen.dart';
import 'package:pulse_flutter/screens/settings_about_screen.dart';
import 'package:pulse_flutter/screens/help_faq_screen.dart';
import 'package:pulse_flutter/screens/support_center_screen.dart';
import 'package:pulse_flutter/screens/support_ticket_detail_screen.dart';
import 'package:pulse_flutter/screens/settings_system_device_screen.dart';
import 'package:pulse_flutter/screens/legal_viewer_screen.dart';
import 'package:pulse_flutter/screens/native_file_viewer_screen.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/screens/settings_appearance_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_accent_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_shape_screen.dart';
import 'package:pulse_flutter/screens/settings_niosid_screen.dart';
import 'package:pulse_flutter/screens/settings_security_screen.dart';
import 'package:pulse_flutter/screens/settings_plus_store_screen.dart';
import 'package:pulse_flutter/screens/settings_language_region_screen.dart';
import 'package:pulse_flutter/screens/settings_notifications_screen.dart';
import 'package:pulse_flutter/screens/settings_privacy_screen.dart';
import 'package:pulse_flutter/screens/privacy_rule_detail_screen.dart';
import 'package:pulse_flutter/screens/blocked_users_screen.dart';
import 'package:pulse_flutter/screens/settings_storage_screen.dart';
import 'package:pulse_flutter/screens/splash_screen.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/screens/settings_chats_screen.dart';
import 'package:pulse_flutter/screens/calls/active_call_screen.dart';
import 'package:pulse_flutter/screens/calls/outgoing_call_screen.dart';
import 'package:pulse_flutter/screens/miniapps/miniapp_screen.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/features/chats/presentation/people_picker_screen.dart';
import 'package:pulse_flutter/features/chats/application/people_picker_controller.dart';
import 'package:pulse_flutter/features/chats/presentation/create_group_members_screen.dart';
import 'package:pulse_flutter/features/chats/presentation/create_group_details_screen.dart';
import 'package:pulse_flutter/features/chats/presentation/create_channel_screen.dart';

class AppRouter {
  static final incomingRoute = IncomingAppRoute();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}

Page<void> _page(GoRouterState state, Widget child, {LocalKey? pageKey}) {
  return MaterialPage<void>(key: pageKey ?? state.pageKey, child: child);
}

Page<void> _m3eEntryPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  LocalKey? pageKey,
}) {
  // With reduced motion both directions are instant.
  final bool reduceMotion = context.reduceMotion;
  return CustomTransitionPage<void>(
    key: pageKey ?? state.pageKey,
    child: child,
    transitionDuration: reduceMotion
        ? Duration.zero
        : M3Durations.spatialDefault,
    reverseTransitionDuration: reduceMotion
        ? Duration.zero
        : M3Durations.effectsSlow,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // Fade through: the entry screens have no spatial relationship. The
      // pop fades out early instead of replaying the fade-in interval
      // backwards, which would keep the page opaque for most of the pop.
      return DualTransitionBuilder(
        animation: animation,
        forwardBuilder:
            (
              BuildContext context,
              Animation<double> animation,
              Widget? child,
            ) => FadeTransition(
              opacity: animation.drive(
                CurveTween(
                  curve: const Interval(
                    0.0,
                    0.4,
                    curve: M3SpringCurves.effectsDefault,
                  ),
                ),
              ),
              child: ScaleTransition(
                scale: animation.drive(
                  Tween<double>(
                    begin: 0.92,
                    end: 1.0,
                  ).chain(CurveTween(curve: M3SpringCurves.spatialDefault)),
                ),
                child: child,
              ),
            ),
        reverseBuilder:
            (
              BuildContext context,
              Animation<double> animation,
              Widget? child,
            ) => FadeTransition(
              opacity: animation.drive(
                Tween<double>(begin: 1.0, end: 0.0).chain(
                  CurveTween(
                    curve: const Interval(
                      0.0,
                      0.3,
                      curve: M3SpringCurves.effectsFast,
                    ),
                  ),
                ),
              ),
              child: child,
            ),
        child: child,
      );
    },
  );
}

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refreshListenable = ValueNotifier<int>(0);
  ref.onDispose(refreshListenable.dispose);

  ref.listen(authProvider, (AuthState? previous, AuthState next) {
    if (previous?.isAuthenticated != next.isAuthenticated ||
        previous?.hydrated != next.hydrated) {
      refreshListenable.value++;
    }
  });

  void refreshIncomingRoute() => refreshListenable.value++;
  AppRouter.incomingRoute.addListener(refreshIncomingRoute);
  ref.onDispose(
    () => AppRouter.incomingRoute.removeListener(refreshIncomingRoute),
  );

  String? savedDeepLink;

  return GoRouter(
    navigatorKey: AppRouter.navigatorKey,
    initialLocation: kDebugMode && const bool.fromEnvironment('IMAGE_DEMO')
        ? ExtendedImageDemoScreen.routePath
        : '/',
    refreshListenable: refreshListenable,
    redirect: (BuildContext context, GoRouterState state) {
      final AuthState authState = ref.read(authProvider);
      if (!authState.hydrated) return null;
      final bool isAuth = authState.isAuthenticated;
      final Uri uri = state.uri;
      final incoming = AppRouter.incomingRoute.take(
        hydrated: authState.hydrated,
      );
      if (incoming != null) {
        if (!isAuth) {
          savedDeepLink = incoming;
          return state.uri.path == '/login' ? null : '/login';
        }
        savedDeepLink = null;
        if (incoming != state.uri.toString()) return incoming;
      }

      // Handle custom scheme (niosmess://...) or absolute web URLs (https://ni-os.ru/...)
      if (uri.scheme == 'niosmess' ||
          (uri.hasScheme &&
              (uri.host == 'ni-os.ru' || uri.host == 'www.ni-os.ru'))) {
        final String? resolved = AppUrlLauncher.resolveInternalAppRoute(uri);
        if (resolved != null &&
            resolved != uri.toString() &&
            resolved != uri.path) {
          if (!isAuth) {
            savedDeepLink = resolved;
            return '/login';
          }
          return resolved;
        }
      }

      final String path = state.uri.path;

      final bool isPublic =
          path == '/' ||
          path == '/web' ||
          path == '/login' ||
          path == '/onboarding' ||
          path.startsWith('/legal') ||
          path.startsWith('/u/') ||
          path.startsWith('/c/') ||
          path.startsWith('/g/') ||
          path.startsWith('/stickers/') ||
          path.startsWith('/dev/') ||
          path.startsWith('/join');

      if (!isAuth && !isPublic) {
        // Save the intended deep link so we can resume it after login (РОУТ-3)
        savedDeepLink = state.uri.toString();
        return '/login';
      }
      if (isAuth) {
        if (savedDeepLink != null && savedDeepLink!.isNotEmpty) {
          final String target = savedDeepLink!;
          savedDeepLink = null;
          return target;
        }
        if (path == '/login' || path == '/web' || path == '/onboarding') {
          return '/main/chats';
        }
      }
      return null;
    },
    routes: <RouteBase>[
      // Временный dev-экран сравнения просмотрщиков изображений.
      if (kDebugMode)
        GoRoute(
          path: ExtendedImageDemoScreen.routePath,
          pageBuilder: (context, state) =>
              _page(state, const ExtendedImageDemoScreen()),
        ),
      GoRoute(
        path: '/plus/activate',
        builder: (context, state) =>
            PlusActivationScreen(code: state.uri.fragment),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) =>
            _m3eEntryPage(context, state, const SplashScreen()),
      ),
      GoRoute(
        path: '/web',
        pageBuilder: (context, state) => _m3eEntryPage(
          context,
          state,
          LoginScreen(
            initialCode: state.uri.queryParameters['code'],
            initialState: state.uri.queryParameters['state'],
            initialError: state.uri.queryParameters['error'],
            initialErrorDescription:
                state.uri.queryParameters['error_description'],
          ),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) =>
            _m3eEntryPage(context, state, const OnboardingScreen()),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _m3eEntryPage(
          context,
          state,
          LoginScreen(
            initialCode: state.uri.queryParameters['code'],
            initialState: state.uri.queryParameters['state'],
            initialError: state.uri.queryParameters['error'],
            initialErrorDescription:
                state.uri.queryParameters['error_description'],
          ),
        ),
      ),
      GoRoute(
        path: '/contacts',
        pageBuilder: (context, state) => _page(state, const ContactsScreen()),
      ),
      GoRoute(
        path: '/main/contacts',
        redirect: (context, state) => '/contacts',
      ),
      GoRoute(
        path: '/main/profile',
        redirect: (context, state) => '/main/settings',
      ),
      GoRoute(
        path: '/main/:tab',
        pageBuilder: (context, state) => _page(
          state,
          MainShellScreen(
            tab: state.pathParameters['tab'] ?? 'chats',
            selectedChatId: int.tryParse(
              state.uri.queryParameters['chat'] ?? '',
            ),
            highlightMessageId: int.tryParse(
              state.uri.queryParameters['highlight'] ?? '',
            ),
            settingsSection: state.uri.queryParameters['section'],
            // A link to one setting names its row after the section.
            settingsAnchor:
                state.uri.queryParameters['anchor'] ??
                (state.uri.fragment.isEmpty ? null : state.uri.fragment),
          ),
          pageKey: kIsWeb
              ? state.pageKey
              : const ValueKey<String>('main-shell'),
        ),
      ),
      GoRoute(
        path: '/chats/folders',
        pageBuilder: (context, state) =>
            _page(state, const ChatFoldersScreen()),
      ),
      GoRoute(
        path: '/new-message',
        pageBuilder: (context, state) {
          final modeStr = state.uri.queryParameters['mode'];
          final mode = modeStr == 'secret'
              ? PeoplePickerMode.secret
              : PeoplePickerMode.direct;
          return _page(state, PeoplePickerScreen(mode: mode));
        },
      ),
      GoRoute(
        path: '/new-group/members',
        pageBuilder: (context, state) =>
            _page(state, const CreateGroupMembersScreen()),
      ),
      GoRoute(
        path: '/new-group/details',
        pageBuilder: (context, state) =>
            _page(state, const CreateGroupDetailsScreen()),
      ),
      GoRoute(
        path: '/new-channel',
        pageBuilder: (context, state) =>
            _page(state, const CreateChannelScreen()),
      ),
      GoRoute(
        path: '/chat/create',
        redirect: (context, state) {
          final type = state.uri.queryParameters['type'];
          if (type == 'channel') return '/new-channel';
          if (type == 'group') return '/new-group/members';
          return '/new-message';
        },
      ),
      GoRoute(
        path: '/join',
        pageBuilder: (context, state) => _page(
          state,
          JoinChatScreen(initialSlug: state.uri.queryParameters['slug']),
        ),
      ),
      GoRoute(
        path: '/join/:slug',
        redirect: (context, state) =>
            '/join?slug=${state.pathParameters['slug']}',
      ),
      GoRoute(
        path: '/c/:slug',
        redirect: (context, state) => '/u/${state.pathParameters['slug']}',
      ),
      GoRoute(
        path: '/chat/:chatId',
        redirect: (context, state) => kIsWeb
            ? Uri(
                path: '/main/chats',
                queryParameters: {
                  'chat': state.pathParameters['chatId']!,
                  if (state.uri.queryParameters['highlight'] != null)
                    'highlight': state.uri.queryParameters['highlight']!,
                },
              ).toString()
            : null,
        pageBuilder: (context, state) => _page(
          state,
          ChatDetailScreen(
            chatId: state.pathParameters['chatId']!,
            highlightMessageId: int.tryParse(
              state.uri.queryParameters['highlight'] ?? '',
            ),
          ),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/chat/dm/:username',
        redirect: (context, state) =>
            '/profile/${state.pathParameters['username']}',
      ),
      GoRoute(
        path: '/chat/support',
        redirect: (context, state) => '/support',
      ),
      GoRoute(
        path: '/support',
        pageBuilder: (context, state) =>
            _page(state, const SupportCenterScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/support/:ticketId',
        pageBuilder: (context, state) {
          final int ticketId =
              int.tryParse(state.pathParameters['ticketId'] ?? '') ?? 0;
          return _page(
            state,
            SupportTicketDetailScreen(ticketId: ticketId),
            pageKey: state.pageKey,
          );
        },
      ),
      GoRoute(
        path: '/media-viewer',
        pageBuilder: (context, state) {
          final String url = Uri.decodeComponent(
            state.uri.queryParameters['url'] ?? '',
          );
          final String typeRaw = state.uri.queryParameters['type'] ?? '';
          final MediaType mediaType = typeRaw == 'image'
              ? MediaType.image
              : typeRaw == 'video'
              ? MediaType.video
              : MediaType.other;
          final Object? extra = state.extra;
          List<MediaViewerItem>? playlist;
          int initialIndex = 0;
          String? e2eeKey;
          String? heroTag;

          if (extra is String) {
            e2eeKey = extra;
          } else if (extra is Map<String, dynamic>) {
            e2eeKey = extra['e2eeKey'] as String?;
            heroTag = extra['heroTag'] as String?;
            playlist = extra['playlist'] as List<MediaViewerItem>?;
            initialIndex = (extra['initialIndex'] as int?) ?? 0;
          }

          // Reduced motion: no hero flight and no fade — the page swaps
          // instantly in both directions.
          final bool reduceMotion = context.reduceMotion;
          final bool hasHero =
              heroTag != null ||
              (playlist != null &&
                  playlist.isNotEmpty &&
                  playlist[initialIndex.clamp(0, playlist.length - 1)].heroTag !=
                      null);
          return CustomTransitionPage<void>(
            key: state.pageKey,
            opaque: false,
            barrierColor: Colors.transparent,
            transitionDuration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 260),
            reverseTransitionDuration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 210),
            // When Hero carries the spatial flight, only fade smoothly. When
            // opening without a Hero tag, add a subtle spring-decel scale so
            // the viewer never pops in harshly.
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  final Animation<double> fade = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  if (hasHero) {
                    return FadeTransition(opacity: fade, child: child);
                  }
                  final Animation<double> scale = Tween<double>(
                    begin: 0.94,
                    end: 1.0,
                  ).animate(fade);
                  return FadeTransition(
                    opacity: fade,
                    child: ScaleTransition(scale: scale, child: child),
                  );
                },
            child: MediaViewerScreen(
              url: url,
              title: Uri.decodeComponent(
                state.uri.queryParameters['title'] ?? 'Attachment',
              ),
              mediaType: mediaType,
              e2eeFileKey: e2eeKey,
              heroTag: heroTag,
              playlist: playlist,
              initialIndex: initialIndex,
            ),
          );
        },
      ),
      GoRoute(
        path: '/channel/:channelId/post/:postId/comments',
        pageBuilder: (context, state) => _page(
          state,
          PostCommentsScreen(
            channelId:
                int.tryParse(state.pathParameters['channelId'] ?? '') ?? 0,
            postId: int.tryParse(state.pathParameters['postId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/chat/:chatId/topics',
        pageBuilder: (context, state) => _page(
          state,
          GroupTopicsScreen(
            chatId: int.tryParse(state.pathParameters['chatId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/chat/:chatId/members',
        pageBuilder: (context, state) => _page(
          state,
          ChatMembersScreen(
            chatId: int.tryParse(state.pathParameters['chatId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/chat/:chatId/manage',
        pageBuilder: (context, state) => _page(
          state,
          ChatManageScreen(
            chatId: int.tryParse(state.pathParameters['chatId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/chat/:chatId/profile',
        pageBuilder: (context, state) => _page(
          state,
          GroupProfileScreen(
            chatId: int.tryParse(state.pathParameters['chatId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/profile/:username',
        pageBuilder: (context, state) => _page(
          state,
          PublicProfileScreen(username: state.pathParameters['username']!),
        ),
      ),
      GoRoute(
        path: '/g/:username',
        pageBuilder: (context, state) => _page(
          state,
          PublicProfileScreen(username: state.pathParameters['username']!),
        ),
      ),
      GoRoute(
        path: '/u/:slug',
        redirect: (context, state) {
          final String slug = state.pathParameters['slug'] ?? '';
          if (slug.startsWith('+')) {
            return '/join?slug=${Uri.encodeComponent(slug)}';
          }
          final String cleanSlug = slug.startsWith('@')
              ? slug.substring(1)
              : slug;
          return '/profile/$cleanSlug';
        },
      ),
      GoRoute(
        path: '/stickers/:setId',
        pageBuilder: (context, state) => _page(
          state,
          StickerSetScreen(
            setId: int.tryParse(state.pathParameters['setId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/contact/:username',
        redirect: (context, state) =>
            '/profile/${state.pathParameters['username']}',
      ),
      GoRoute(
        path: '/settings',
        redirect: (context, state) {
          final String? section = state.uri.queryParameters['section'];
          return section != null
              ? '/main/settings?section=$section'
              : '/main/settings';
        },
      ),
      // Dissolved into Chats, Notifications and Data: old links land on
      // Notifications, which kept the delivery rules that did the saving.
      GoRoute(
        path: '/settings/energy-saving',
        redirect: (context, state) => kIsWeb
            ? webSettingsRedirect(state.uri)
            : '/settings/notifications',
      ),
      GoRoute(
        path: '/settings/plus',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsPlusScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/plus/store',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsPlusStoreScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/appearance',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsAppearanceScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/appearance/accent',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsAppearanceAccentScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/appearance/shape',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsAppearanceShapeScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/chats',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsChatsScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/language-region',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsLanguageRegionScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/account',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsAccountScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/account/delete',
        pageBuilder: (context, state) => _page(
          state,
          const AccountDeletionScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/account/password',
        pageBuilder: (context, state) => _page(
          state,
          const SettingsPasswordScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/privacy',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsPrivacyScreen(), pageKey: state.pageKey),
      ),
      // The guards that used to sit under Privacy: the app lock, its timeout,
      // the Nios ID page and the secret-chat hardening switches.
      GoRoute(
        path: '/settings/security',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsSecurityScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/niosid',
        pageBuilder: (context, state) => _page(
          state,
          const SettingsNiosIdScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/privacy/rule/:key',
        pageBuilder: (context, state) => _page(
          state,
          PrivacyRuleDetailScreen(ruleKey: state.pathParameters['key']!),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/privacy/blocked-users',
        pageBuilder: (context, state) =>
            _page(state, const BlockedUsersScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/storage',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsStorageScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/about',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SettingsAboutScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/help/faq',
        pageBuilder: (context, state) =>
            _page(state, const HelpFaqScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/system-device',
        redirect: (BuildContext context, GoRouterState state) {
          if (kIsWeb) return '/settings/about';
          return null;
        },
        pageBuilder: (context, state) => _page(
          state,
          const SettingsSystemDeviceScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/e2ee',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const E2eeSettingsScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/settings/notifications',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) => _page(
          state,
          const SettingsNotificationsScreen(),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/settings/preferences',
        redirect: (context, state) => kIsWeb
            ? webSettingsRedirect(state.uri)
            : '/settings/notifications',
      ),
      GoRoute(
        path: '/settings/sessions',
        redirect: (context, state) =>
            kIsWeb ? webSettingsRedirect(state.uri) : null,
        pageBuilder: (context, state) =>
            _page(state, const SessionsScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/legal/privacy',
        pageBuilder: (context, state) => _page(
          state,
          const LegalViewerScreen(docType: LegalDocType.privacy),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/legal/tos',
        pageBuilder: (context, state) => _page(
          state,
          const LegalViewerScreen(docType: LegalDocType.tos),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/legal/terms',
        pageBuilder: (context, state) => _page(
          state,
          const LegalViewerScreen(docType: LegalDocType.tos),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/legal/consent',
        pageBuilder: (context, state) => _page(
          state,
          const LegalViewerScreen(docType: LegalDocType.consent),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/file-viewer',
        pageBuilder: (context, state) {
          final url = state.uri.queryParameters['url'];
          final localPath = state.uri.queryParameters['path'];
          final fileName = state.uri.queryParameters['name'] ?? '';
          final fileType = FileTypeDetector.detect(fileName: fileName);
          final Object? extra = state.extra;
          Uint8List? bytes;
          String? e2eeKey;
          if (extra is Uint8List) {
            bytes = extra;
          } else if (extra is String && extra.isNotEmpty) {
            e2eeKey = extra;
          } else if (extra is Map) {
            if (extra['bytes'] is Uint8List) {
              bytes = extra['bytes'] as Uint8List;
            }
            if (extra['e2eeFileKey'] is String) {
              e2eeKey = extra['e2eeFileKey'] as String;
            }
          }
          return _page(
            state,
            NativeFileViewerScreen(
              fileName: fileName,
              fileType: fileType,
              url: url,
              localPath: localPath,
              bytes: bytes,
              e2eeFileKey: e2eeKey,
            ),
            pageKey: state.pageKey,
          );
        },
      ),
      GoRoute(
        path: '/niosgram/create',
        pageBuilder: (context, state) {
          final bool autoPick = state.extra is bool
              ? state.extra as bool
              : false;
          return _page(
            state,
            CreatePostScreen(autoPickMedia: autoPick),
            pageKey: state.pageKey,
          );
        },
      ),
      GoRoute(
        path: '/camera/capture',
        // Typed page: the screen pops with the path of the photo it took.
        pageBuilder: (context, state) => MaterialPage<String>(
          key: state.pageKey,
          child: const QuickCameraCaptureScreen(),
        ),
      ),
      GoRoute(
        path: '/niosgram/saved',
        pageBuilder: (context, state) =>
            _page(state, const NiosgramSavedScreen()),
      ),
      GoRoute(
        path: '/niosgram/video',
        pageBuilder: (context, state) => _page(
          state,
          NiosgramVideoScreen(url: state.uri.queryParameters['url'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/niosgram/post/:postId',
        pageBuilder: (context, state) => _page(
          state,
          FeedPostScreen(
            postId: int.tryParse(state.pathParameters['postId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/niosgram/post/:postId/comments',
        pageBuilder: (context, state) => _page(
          state,
          PostCommentsScreen(
            channelId: 0,
            postId: int.tryParse(state.pathParameters['postId'] ?? '') ?? 0,
          ),
        ),
      ),
      GoRoute(
        path: '/call/outgoing',
        pageBuilder: (context, state) {
          final Object? extra = state.extra;
          final OutgoingCallArgs args = extra is OutgoingCallArgs
              ? extra
              : OutgoingCallArgs(
                  username: state.uri.queryParameters['username'] ?? '',
                  displayName: state.uri.queryParameters['displayName'] ?? '',
                  avatarUrl: state.uri.queryParameters['avatarUrl'],
                  isVideo: state.uri.queryParameters['isVideo'] == '1',
                );
          return _page(
            state,
            OutgoingCallScreen(args: args),
            pageKey: state.pageKey,
          );
        },
      ),
      GoRoute(
        path: '/call/dm/:username',
        pageBuilder: (context, state) {
          final Object? extra = state.extra;
          final OutgoingCallArgs args = extra is OutgoingCallArgs
              ? extra
              : OutgoingCallArgs(
                  username: state.pathParameters['username']!,
                  displayName: state.uri.queryParameters['displayName'] ?? '',
                  avatarUrl: state.uri.queryParameters['avatarUrl'],
                  isVideo: state.uri.queryParameters['isVideo'] == '1',
                );
          return _page(
            state,
            OutgoingCallScreen(args: args),
            pageKey: state.pageKey,
          );
        },
      ),
      GoRoute(
        path: '/call/:callId',
        pageBuilder: (context, state) =>
            _page(state, const ActiveCallScreen(), pageKey: state.pageKey),
      ),
      GoRoute(
        path: '/miniapps/:username',
        pageBuilder: (context, state) => _page(
          state,
          MiniAppScreen(botUsername: state.pathParameters['username']!),
          pageKey: state.pageKey,
        ),
      ),
      GoRoute(
        path: '/:pathMatch(.*)',
        pageBuilder: (context, state) => _page(
          state,
          Scaffold(body: Center(child: Text(context.l10n.routerNotFound))),
        ),
      ),
    ],
  );
});
