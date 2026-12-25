import 'package:pulse_flutter/core/platform/client_capabilities.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/screens/onboarding_screen.dart';
import 'package:pulse_flutter/widgets/about/morphing_brand_mark.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAuthNotifier extends AuthNotifier {
  MockAuthNotifier({this.authenticated = false});

  final bool authenticated;

  @override
  AuthState build() {
    return AuthState(
      hydrated: true,
      busy: false,
      session: authenticated
          ? const AuthSession(
              accessToken: 'mock_token',
              userId: 1,
              username: 'testuser',
              displayName: 'Test User',
            )
          : null,
      pendingIdentifier: null,
      error: null,
      profile: authenticated
          ? const ApiProfile(
              id: 1,
              username: 'testuser',
              displayName: 'Test User',
              bio: 'test bio',
            )
          : null,
    );
  }

  @override
  Future<void> refreshProfile() async {}
}

Widget _buildTestApp({
  required String initialLocation,
  List<dynamic> overrides = const [],
  String locale = 'en',
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) {
  final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(
        path: '/onboarding',
        builder: (BuildContext context, GoRouterState state) =>
            const OnboardingScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('Register Target')),
      ),
      GoRoute(
        path: '/login',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('Login Target')),
      ),
      GoRoute(
        path: '/main/chats',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('Chats Target')),
      ),
    ],
  );

  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp.router(
      routerConfig: router,
      locale: Locale(locale),
      theme: ThemeData(useMaterial3: true, brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Unified Onboarding Screen (4 slides with Language & Timezone)', () {
    testWidgets(
      'browser resize preserves the selected slide across layout branches',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1280, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _buildTestApp(
              initialLocation: '/onboarding',
              overrides: [
                clientCapabilitiesProvider.overrideWithValue(
                  const ClientCapabilities(
                    isWeb: true,
                    platform: TargetPlatform.windows,
                  ),
                ),
              ],
            ),
          );
          await _pumpFrames(tester, 8);
          await tester.tap(find.byKey(const ValueKey('onboarding-step-3')));
          await _pumpFrames(tester, 8);
          for (final size in [const Size(320, 800), const Size(1280, 800)]) {
            tester.view.physicalSize = size;
            await _pumpFrames(tester, 12);
            expect(
              tester.widget<PageView>(find.byType(PageView)).controller!.page,
              closeTo(3, .001),
            );
            expect(
              find.text('Choose your language').hitTestable(),
              findsOneWidget,
            );
            expect(find.bySemanticsLabel('English English'), findsNothing);
            expect(find.bySemanticsLabel('English'), findsWidgets);
            expect(tester.takeException(), isNull);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'step targets and language labels fit 320dp at 200% in both themes and locales',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final locale in ['ru', 'en']) {
          for (final brightness in Brightness.values) {
            await tester.pumpWidget(
              _buildTestApp(
                initialLocation: '/onboarding',
                locale: locale,
                textScale: 2,
                brightness: brightness,
              ),
            );
            await _pumpFrames(tester, 12);
            for (var i = 0; i < 4; i++) {
              final size = tester.getSize(
                find.byKey(ValueKey('onboarding-step-$i')),
              );
              expect(size.width, greaterThanOrEqualTo(48));
              expect(size.height, greaterThanOrEqualTo(48));
            }
            await tester.tap(find.byKey(const ValueKey('onboarding-step-3')));
            await _pumpFrames(tester, 12);
            final system = find.text(locale == 'ru' ? 'Системная' : 'System');
            await tester.ensureVisible(system);
            expect(system, findsOneWidget);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      },
    );

    testWidgets(
      'Renders Hero header with MorphingBrandMark, indicators and navigation buttons',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(initialLocation: '/onboarding'));
        await _pumpFrames(tester, 4);

        // Hero brand logo
        expect(find.byType(MorphingBrandMark), findsOneWidget);
        expect(find.text('NiosMess'), findsOneWidget);

        // Slide 1 Content (Welcome + Live Canvas atmospheres)
        expect(find.text('A calm rhythm for every chat'), findsOneWidget);
        expect(find.text('Forest'), findsOneWidget);
        expect(find.text('Sea'), findsOneWidget);

        // Indicators and Buttons
        expect(find.text('Next'), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
      },
    );

    testWidgets(
      'Swiping carousel slides advances through calls, privacy toggle, and language setup',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(initialLocation: '/onboarding'));
        await _pumpFrames(tester, 4);

        expect(find.text('A calm rhythm for every chat'), findsOneWidget);

        // Drag to slide 2 (Calls & voice wave)
        await tester.drag(find.byType(PageView), const Offset(-450, 0));
        await _pumpFrames(tester, 12);
        expect(find.text('Fast calls with less friction'), findsOneWidget);
        expect(find.text('Preview voice wave'), findsOneWidget);

        // Drag to slide 3 (Redesigned cohesive Privacy card)
        await tester.drag(find.byType(PageView), const Offset(-450, 0));
        await _pumpFrames(tester, 12);
        expect(find.text('Private by default'), findsOneWidget);
        expect(
          find.text('Camera EXIF · GPS 55.75°N · UTM tags'),
          findsOneWidget,
        );

        final privacySwitch = find.byKey(
          const ValueKey('onboarding-privacy-switch'),
        );
        await tester.ensureVisible(privacySwitch);
        await tester.tap(privacySwitch);
        await _pumpFrames(tester, 8);
        expect(
          find.text('Keys on device · EXIF and UTM stripped'),
          findsOneWidget,
        );

        // Drag to slide 4 (Language, Theme & Timezone setup)
        await tester.drag(find.byType(PageView), const Offset(-450, 0));
        await _pumpFrames(tester, 12);
        expect(find.text('Choose your language'), findsOneWidget);
        expect(find.text('Get started'), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping Skip jumps directly to slide 4 (Language & Timezone)',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(initialLocation: '/onboarding'));
        await _pumpFrames(tester, 4);

        expect(find.text('A calm rhythm for every chat'), findsOneWidget);

        // Tap Skip on Slide 0
        await tester.tap(find.text('Skip'));
        await _pumpFrames(tester, 8);
        expect(
          tester.widget<PageView>(find.byType(PageView)).controller!.page,
          closeTo(3, 0.01),
          reason: 'Reduced motion must move directly to the last page.',
        );
        await _pumpFrames(tester, 8);

        expect(find.text('Choose your language'), findsOneWidget);
        expect(find.text('Get started'), findsOneWidget);
      },
    );

    testWidgets('Completing onboarding on slide 4 navigates to /login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildTestApp(initialLocation: '/onboarding'));
      await _pumpFrames(tester, 4);

      // Skip to slide 4
      await tester.tap(find.text('Skip'));
      await _pumpFrames(tester, 8);

      expect(find.text('Login Target'), findsNothing);

      // Tap Get started
      await tester.tap(find.text('Get started'));
      await _pumpFrames(tester, 6);

      expect(find.text('Login Target'), findsOneWidget);
    });

    testWidgets(
      'When already authenticated, completing onboarding routes to /main/chats',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _buildTestApp(
            initialLocation: '/onboarding',
            overrides: [
              authProvider.overrideWith(
                () => MockAuthNotifier(authenticated: true),
              ),
            ],
          ),
        );
        await _pumpFrames(tester, 4);

        // Skip to slide 4
        await tester.tap(find.text('Skip'));
        await _pumpFrames(tester, 8);

        expect(find.text('Chats Target'), findsNothing);

        await tester.tap(find.text('Get started'));
        await _pumpFrames(tester, 6);

        expect(find.text('Chats Target'), findsOneWidget);
      },
    );
  });
}
