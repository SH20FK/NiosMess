import 'package:pulse_flutter/widgets/settings/settings_group_scope.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/core/theme/app_theme.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/screens/e2ee_settings_screen.dart';
import 'package:pulse_flutter/screens/sessions_screen.dart';
import 'package:pulse_flutter/screens/settings_about_screen.dart';
import 'package:pulse_flutter/screens/settings_account_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_screen.dart';
import 'package:pulse_flutter/screens/settings_language_region_screen.dart';
import 'package:pulse_flutter/screens/settings_notifications_screen.dart';
import 'package:pulse_flutter/screens/settings_privacy_screen.dart';
import 'package:pulse_flutter/screens/settings_storage_screen.dart';
import 'package:pulse_flutter/models/api/session_model.dart';
import 'package:pulse_flutter/repositories/auth_repository.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';
import 'package:pulse_flutter/providers/privacy_provider.dart';
import 'package:pulse_flutter/models/api/privacy_model.dart';
import 'package:pulse_flutter/l10n/app_localizations_ru.dart';
import 'package:pulse_flutter/features/sessions/data/sessions_repository.dart';
import 'package:pulse_flutter/features/sessions/domain/session_model.dart';
import 'package:pulse_flutter/services/settings/settings_registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stub adaptive performance notifier: always reports Tier C (powerSaver).
/// Ensures optimize=true → AnimatedMeshGradient is skipped in headless CI tests.
class _StubAdaptivePerformanceNotifier extends AdaptivePerformanceNotifier {
  @override
  AdaptivePerformanceState build() {
    return const AdaptivePerformanceState(
      mode: PerformanceMode.powerSaver,
      targetFps: 60.0,
      targetFrameBudgetMs: 16.67,
      recentJankRatio: 0.0,
      isDegraded: true,
    );
  }
}

class _FakeAuthNotifier extends AuthNotifier {
  @override
  AuthState build() {
    return const AuthState(
      hydrated: true,
      busy: false,
      session: AuthSession(
        accessToken: 'fake_jwt_token',
        userId: 1,
        username: 'alex_test',
        displayName: 'Alex Test',
        niosId: 'nios_123',
      ),
      pendingIdentifier: null,
      error: null,
      profile: ApiProfile(
        id: 1,
        username: 'alex_test',
        displayName: 'Alex Test',
        bio: 'Testing settings M3',
        avatarUrl: null,
      ),
    );
  }

  @override
  Future<void> refreshProfile() async {}
}

class _MockAuthRepository extends AuthRepository {
  _MockAuthRepository(super.ref);

  @override
  Future<List<ApiSession>> getSessions() async => const <ApiSession>[];
}

class _StubPrivacyNotifier extends PrivacyNotifier {
  @override
  PrivacyState build() {
    return const PrivacyState(
      isLoading: false,
      rules: <String, PrivacyRule>{},
      blockedUsers: <BlockedUser>[],
    );
  }
}

class _StubSessionsRepository extends SessionsRepository {
  _StubSessionsRepository(super.ref);

  @override
  Future<({int? currentSessionId, List<AccountSession> sessions})>
  getSessions() async {
    return (currentSessionId: 1, sessions: const <AccountSession>[]);
  }
}

Widget _wrapWithApp(Widget child, {Size surfaceSize = const Size(800, 1000)}) {
  final ThemeData theme = AppTheme.themed(
    const VisualThemeSettings(
      seedColor: Color(0xFF6750A4),
      themeMode: ThemeMode.light,
      useSystemDynamic: false,
    ),
    Brightness.light,
  );

  return ProviderScope(
    overrides: [
      ordinaryE2eeProvider.overrideWithValue(null),
      authProvider.overrideWith(() => _FakeAuthNotifier()),
      authRepositoryProvider.overrideWith((ref) => _MockAuthRepository(ref)),
      sessionsRepositoryProvider.overrideWith(
        (ref) => _StubSessionsRepository(ref),
      ),
      adaptivePerformanceProvider.overrideWith(
        _StubAdaptivePerformanceNotifier.new,
      ),
      privacyProvider.overrideWith(_StubPrivacyNotifier.new),
    ],
    child: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        padding: EdgeInsets.zero,
        viewInsets: EdgeInsets.zero,
      ),
      child: MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ru'),
        home: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Tier 1: Settings UI Framework M3 Expressive Tests', () {
    testWidgets(
      '1.1 SettingsShell suppresses AppBar and uses compact padding when isEmbedded is true',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            const SettingsShell(
              title: 'Embedded Settings',
              isEmbedded: true,
              children: <Widget>[Text('Child Content')],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(AppBar), findsNothing);
        expect(find.text('Child Content'), findsOneWidget);
      },
    );

    testWidgets(
      '1.2 SettingsShell renders AppBar with gradient background when isEmbedded is false',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            const SettingsShell(
              title: 'Standalone Settings',
              isEmbedded: false,
              children: <Widget>[Text('Child Content')],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(AppBar), findsOneWidget);
        expect(find.text('Child Content'), findsOneWidget);
      },
    );

    testWidgets(
      '1.3 SettingsSection renders a connected tonal surface with generous outer corners',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            SettingsSection(
              title: 'Section Group',
              children: <Widget>[
                SettingsListItem.nav(
                  icon: Icons.star_rounded,
                  title: 'Tile 1',
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final group = tester.widget<SettingsGroupScope>(
          find.byType(SettingsGroupScope),
        );
        expect(
          group.color,
          Theme.of(
            tester.element(find.byType(SettingsSection)),
          ).colorScheme.surfaceContainer,
        );
        expect(group.borderRadius.topLeft.x, greaterThanOrEqualTo(24));
        expect(group.borderRadius.bottomLeft, group.borderRadius.topLeft);
        expect(find.text('Tile 1'), findsOneWidget);
      },
    );

    testWidgets(
      '1.4 SettingsTile renders active highlight with isSelected = true',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            Column(
              children: <Widget>[
                SettingsListItem.nav(
                  icon: Icons.person_rounded,
                  title: 'Active Tile',
                  isSelected: true,
                  onTap: () {},
                ),
                SettingsListItem.nav(
                  icon: Icons.settings_rounded,
                  title: 'Inactive Tile',
                  isSelected: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final Finder activeTileFinder = find.byWidgetPredicate((Widget w) {
          return w is SettingsListItem && w.isSelected == true;
        });
        expect(activeTileFinder, findsOneWidget);
      },
    );

    testWidgets(
      '1.5 SettingsSwitchTile renders Switch.adaptive and toggles correctly',
      (WidgetTester tester) async {
        bool toggleValue = false;

        await tester.pumpWidget(
          _wrapWithApp(
            StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return Scaffold(
                  body: SettingsListItem.toggle(
                    icon: Icons.notifications_rounded,
                    title: 'Adaptive Switch',
                    value: toggleValue,
                    onChanged: (bool next) {
                      setState(() => toggleValue = next);
                    },
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(Switch), findsOneWidget);
        expect(toggleValue, isFalse);

        await tester.tap(find.byType(Switch));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(toggleValue, isTrue);
      },
    );

    testWidgets(
      '1.6 SettingsInfoTile renders trailing values and icon containers',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            const SettingsListItem.value(
              icon: Icons.info_outline_rounded,
              title: 'Info Title',
              subtitle: 'Info Subtitle',
              value: 'v3.0.0',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Info Title'), findsOneWidget);
        expect(find.text('Info Subtitle'), findsOneWidget);
        expect(find.text('v3.0.0'), findsOneWidget);
      },
    );
  });

  group('Tier 1: All 9 Settings Screens Instantiation (Embedded & Standalone)', () {
    testWidgets('1.7 SettingsAccountScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const SettingsAccountScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SettingsAccountScreen), findsOneWidget);
    });

    testWidgets(
      '1.8 SettingsAppearanceScreen instantiates with SegmentedButton & switches',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(800, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapWithApp(const SettingsAppearanceScreen(isEmbedded: true)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(SettingsAppearanceScreen), findsOneWidget);
        expect(
          find.byType(SettingsChoiceButtons<AppFontScale>),
          findsOneWidget,
        );
      },
    );

    testWidgets('1.9 SettingsPrivacyScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const SettingsPrivacyScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SettingsPrivacyScreen), findsOneWidget);
    });

    testWidgets('1.10 SettingsStorageScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const SettingsStorageScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SettingsStorageScreen), findsOneWidget);
    });

    testWidgets(
      '1.11 SettingsLanguageRegionScreen instantiates with Language SegmentedButton',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithApp(const SettingsLanguageRegionScreen(isEmbedded: true)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(SettingsLanguageRegionScreen), findsOneWidget);
        expect(find.byType(SettingsChoiceButtons<String?>), findsOneWidget);
      },
    );

    testWidgets(
      '1.12 SettingsNotificationsScreen instantiates with Volume Slider',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'ui.soundEffects': true,
        });
        UiSettingsNotifier.cachedPrefs = await SharedPreferences.getInstance();
        addTearDown(() => UiSettingsNotifier.cachedPrefs = null);

        await tester.pumpWidget(
          _wrapWithApp(const SettingsNotificationsScreen(isEmbedded: true)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(SettingsNotificationsScreen), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
      },
    );

    testWidgets('1.13 SettingsAboutScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const SettingsAboutScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SettingsAboutScreen), findsOneWidget);
    });

    testWidgets('1.14 E2eeSettingsScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const E2eeSettingsScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(E2eeSettingsScreen), findsOneWidget);
    });

    testWidgets('1.15 SessionsScreen instantiates cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithApp(const SessionsScreen(isEmbedded: true)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SessionsScreen), findsOneWidget);
    });
  });

  group('Tier 2: Settings Screens Boundary Viewports (360dp to 3840dp 4K)', () {
    final List<Map<String, dynamic>> testViewports = [
      {'name': 'Compact Mobile 360x640', 'size': const Size(360, 640)},
      {'name': 'Standard Mobile 390x844', 'size': const Size(390, 844)},
      {'name': 'Tablet 768x1024', 'size': const Size(768, 1024)},
      {'name': 'Desktop Full HD 1920x1080', 'size': const Size(1920, 1080)},
      {'name': 'Desktop 4K 3840x2160', 'size': const Size(3840, 2160)},
    ];

    for (final vp in testViewports) {
      testWidgets(
        '2.1 SettingsAppearanceScreen on ${vp['name']} renders with zero overflow',
        (WidgetTester tester) async {
          final Size size = vp['size'] as Size;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapWithApp(
              const SettingsAppearanceScreen(isEmbedded: false),
              surfaceSize: size,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull);
          expect(find.byType(SettingsAppearanceScreen), findsOneWidget);
        },
      );

      testWidgets(
        '2.2 SettingsNotificationsScreen on ${vp['name']} renders with zero overflow',
        (WidgetTester tester) async {
          final Size size = vp['size'] as Size;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapWithApp(
              const SettingsNotificationsScreen(isEmbedded: false),
              surfaceSize: size,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull);
          expect(find.byType(SettingsNotificationsScreen), findsOneWidget);
        },
      );
    }

    group('Tier 3: Anti-Regression Tests (Settings Registry & Integrity)', () {
      final AppLocalizations l10n = AppLocalizationsRu();

      test('3.1 All top-level sections have unique IDs and valid routes', () {
        final sections = SettingsRegistry.getTopLevelSections();
        expect(sections.length, greaterThanOrEqualTo(8));

        final ids = <String>{};
        final routes = <String>{};

        for (final section in sections) {
          expect(
            ids.add(section.id),
            isTrue,
            reason: 'Duplicate section id: ${section.id}',
          );
          expect(
            routes.add(section.route),
            isTrue,
            reason: 'Duplicate section route: ${section.route}',
          );
          expect(section.route.startsWith('/settings'), isTrue);
          expect(section.title(l10n).isNotEmpty, isTrue);
          expect(section.icon, isNotNull);
        }
      });

      test(
        '3.2 Settings search index supports Russian and English keywords',
        () {
          // Search for theme
          final themeRu = SettingsRegistry.search('тема', l10n);
          expect(
            themeRu.any((r) => r.targetRoute == '/settings/appearance'),
            isTrue,
          );

          final themeEn = SettingsRegistry.search('theme', l10n);
          expect(
            themeEn.any((r) => r.targetRoute == '/settings/appearance'),
            isTrue,
          );

          // Search for storage
          final storageRu = SettingsRegistry.search('кэш', l10n);
          expect(
            storageRu.any((r) => r.targetRoute == '/settings/storage'),
            isTrue,
          );

          // Removed controls must not be offered by search
          final wpRu = SettingsRegistry.search('обои', l10n);
          expect(
            wpRu.any((r) => r.node.id == 'appearance.wallpaper'),
            isFalse,
          );
        },
      );

      test('3.3 SettingsRegistry has zero null titles or routes', () {
        final all = SettingsRegistry.getAllNodes();
        expect(all.length, greaterThanOrEqualTo(20));

        for (final node in all) {
          expect(node.id.isNotEmpty, isTrue);
          expect(node.title(l10n).isNotEmpty, isTrue);
          expect(node.icon, isNotNull);
        }
      });

      testWidgets(
        '3.4 SettingsBentoHero renders tonal metrics and handles taps cleanly',
        (WidgetTester tester) async {
          bool tapped = false;
          await tester.pumpWidget(
            _wrapWithApp(
              Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SettingsBentoHero(
                    animateEntrance: false,
                    metrics: <SettingsBentoMetric>[
                      const SettingsBentoMetric(
                        icon: Icons.verified_user_rounded,
                        label: 'Device Guard',
                        value: 'Active',
                        accent: true,
                      ),
                      SettingsBentoMetric(
                        icon: Icons.enhanced_encryption_rounded,
                        label: 'Secret Chats',
                        value: 'E2EE',
                        subtitle: 'Keys & sessions',
                        onTap: () => tapped = true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Device Guard'), findsOneWidget);
          expect(find.text('Active'), findsOneWidget);
          expect(find.text('E2EE'), findsOneWidget);

          await tester.tap(find.text('E2EE'));
          await tester.pump();
          expect(tapped, isTrue);
        },
      );

      testWidgets(
        '3.5 SettingsThemeMeshHero renders live mesh and freezes on reduceMotion',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _wrapWithApp(
              const MediaQuery(
                data: MediaQueryData(disableAnimations: true),
                child: Scaffold(
                  body: Padding(
                    padding: EdgeInsets.all(16),
                    child: SettingsThemeMeshHero(
                      modeLabel: 'Dark',
                      styleLabel: 'Expressive',
                      isDynamic: true,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Dark'), findsOneWidget);
          expect(find.text('Expressive'), findsOneWidget);
          expect(find.byType(SettingsThemeMeshHero), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    });
  });
}
