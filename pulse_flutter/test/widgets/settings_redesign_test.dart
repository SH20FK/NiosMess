import 'dart:ui' as ui;
import 'package:universal_io/io.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/storage/local_storage_service.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/theme/app_theme.dart';
import 'package:pulse_flutter/features/settings/application/settings_health_controller.dart';
import 'package:pulse_flutter/features/settings/domain/settings_issue.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/features/settings/presentation/profile_screen.dart';
import 'package:pulse_flutter/features/sessions/data/sessions_repository.dart';
import 'package:pulse_flutter/features/sessions/domain/session_model.dart';
import 'package:pulse_flutter/widgets/motion/m3_reveal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    hydrated: true,
    session: AuthSession(
      accessToken: 'isolated-test',
      userId: 81,
      username: 'alex_demo',
      displayName: 'Александр',
    ),
    profile: ApiProfile(
      id: 81,
      username: 'alex_demo',
      displayName: 'Александр',
      bio: '',
    ),
    busy: false,
    pendingIdentifier: null,
    error: null,
  );
  @override
  Future<void> refreshProfile() async {}
}

AccountSession _device(int id, {bool current = false}) => AccountSession(
  id: id,
  isCurrent: current,
  deviceName: 'Device $id',
  platform: 'Android',
  ipAddress: '2001:db8::$id',
  appVersion: '3.143.0',
  approximateRegion: 'Test region',
  createdAt: DateTime.utc(2026, 11, 8),
  lastActiveAt: DateTime.utc(2026, 11, 8, 10),
);

class _Sessions extends SessionsRepository {
  _Sessions(super.ref);

  @override
  Future<({int? currentSessionId, List<AccountSession> sessions})>
  getSessions() async => (
    currentSessionId: 1,
    sessions: <AccountSession>[_device(1, current: true), _device(2)],
  );
}

class _Storage extends StorageSnapshotNotifier {
  @override
  Future<LocalStorageSnapshot> build() async =>
      const LocalStorageSnapshot.empty();
}

// Rows tick when tapped. The real service reaches for audio plugins, and a
// capture run lets those calls fail in real time.
class _Sound extends SoundService {
  @override
  Future<void> playEvent(SoundEvent event, {double? volume}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const captureDir = String.fromEnvironment('NIOS_SETTINGS_CAPTURE_DIR');
  const iconFontPath = String.fromEnvironment('NIOS_SETTINGS_ICON_FONT');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // The settings keep the instance they loaded: without a fresh one the
    // section opened in one test is still open in the next.
    final previous = UiSettingsNotifier.cachedPrefs;
    UiSettingsNotifier.cachedPrefs = await SharedPreferences.getInstance();
    addTearDown(() => UiSettingsNotifier.cachedPrefs = previous);
  });

  Future<void> showSettings(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Brightness brightness = Brightness.dark,
    String language = 'ru',
    double scale = 1,
    bool reducedMotion = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ProfileScreen()),
        GoRoute(
          path: '/settings/account',
          builder: (_, _) => const Scaffold(body: Text('Account destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    if (captureDir.isNotEmpty) {
      for (final family in ['Onest', 'GolosText', 'BricolageGrotesque']) {
        final asset = switch (family) {
          'Onest' => 'assets/fonts/onest/Onest-Variable.ttf',
          'GolosText' => 'assets/fonts/golos_text/GolosText-Variable.ttf',
          _ =>
            'assets/fonts/bricolage_grotesque/BricolageGrotesque-Variable.ttf',
        };
        await tester.runAsync(
          () => (FontLoader(family)..addFont(rootBundle.load(asset))).load(),
        );
      }
    }
    if (captureDir.isNotEmpty && iconFontPath.isNotEmpty) {
      await tester.runAsync(() async {
        final icons = ByteData.sublistView(
          await File(iconFontPath).readAsBytes(),
        );
        await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(icons))).load();
      });
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          storageSnapshotProvider.overrideWith(_Storage.new),
          sessionsRepositoryProvider.overrideWith(_Sessions.new),
          appSoundProvider.overrideWithValue(_Sound()),
          settingsHealthProvider.overrideWithValue(
            const <SettingsHealthIssue>[],
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.themed(
            VisualThemeSettings(
              seedColor: const Color(0xffa8c7fa),
              themeMode: ThemeMode.dark,
              useSystemDynamic: false,
            ),
            brightness,
          ),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reducedMotion,
            ),
            child: RepaintBoundary(
              key: const ValueKey('settings-capture'),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (captureDir.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('settings-capture')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await Directory(captureDir).create(recursive: true);
      await File(
        '$captureDir/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('settings retain identity and navigation during scrolling', (
    tester,
  ) async {
    await showSettings(tester);
    // The hub says who is signed in on one compact card; the photo, the QR
    // code and editing live in the Account section it opens.
    final card = find.byKey(const ValueKey<String>('settings-profile-card'));
    expect(
      find.descendant(of: card, matching: find.text('Александр')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('@alex_demo')),
      findsOneWidget,
    );
    expect(tester.getSize(card).height, greaterThanOrEqualTo(48));
    await capture(tester, 'settings-dark-expanded');
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -360),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await capture(tester, 'settings-dark-collapsed');
  });

  testWidgets('hub rows show the state of their sections', (tester) async {
    await showSettings(tester);
    Finder inRow(String id, String text) => find.descendant(
      of: find.byKey(ValueKey<String>('settings-destination-$id')),
      matching: find.text(text),
    );
    // Two devices are signed in; the theme of a fresh install follows the
    // system.
    expect(inRow('devices', '2'), findsOneWidget);
    expect(inRow('appearance', 'Системная'), findsOneWidget);
    expect(inRow('language', 'Русский'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the profile card opens the account section', (tester) async {
    await showSettings(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-profile-card')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Account destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Wide windows: the list of sections stays beside the open one. With a
  // capture directory set, these are the pictures the layout is judged by.
  for (final size in const [
    Size(1440, 900),
    Size(1920, 1080),
    Size(2560, 1440),
  ]) {
    final width = size.width.toInt();
    testWidgets('wide settings keep both panes at $width dp', (tester) async {
      await showSettings(tester, size: size, brightness: Brightness.light);
      expect(
        find.byKey(const ValueKey<String>('settings-master-pane')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capture(tester, 'settings-wide-$width-account');

      final appearance = find.byKey(
        const ValueKey<String>('settings-destination-appearance'),
      );
      await tester.ensureVisible(appearance);
      await tester.pumpAndSettle();
      await tester.tap(appearance);
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('settings-master-pane')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await capture(tester, 'settings-wide-$width-appearance');
    });
  }

  testWidgets('reduced motion reveal has no hidden animation ticker', (
    tester,
  ) async {
    var revealed = false;
    var reduced = true;
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, update) {
            change = update;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: M3Reveal(
                revealed: revealed,
                child: const Text('Revealed content'),
              ),
            );
          },
        ),
      ),
    );
    change(() => revealed = true);
    await tester.pump();
    expect(find.text('Revealed content'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    change(() {
      revealed = false;
      reduced = false;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    change(() => reduced = true);
    await tester.pump();
    expect(find.text('Revealed content'), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  for (final language in ['ru', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('settings fit 320dp 200% $language $brightness', (
        tester,
      ) async {
        await showSettings(
          tester,
          size: const Size(320, 800),
          brightness: brightness,
          language: language,
          scale: 2,
          reducedMotion: true,
        );
        expect(tester.takeException(), isNull);
        await capture(tester, 'settings-${brightness.name}-$language-large');
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -480),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('AccountSession.fromJson never misclassifies NiosID as iOS', () {
    final niosSession = AccountSession.fromJson(<String, dynamic>{
      'id': 10,
      'device_info': 'NiosID',
    });
    expect(niosSession.platform, 'unknown');
    expect(niosSession.ipAddress, isEmpty);

    final androidSession = AccountSession.fromJson(<String, dynamic>{
      'id': 11,
      'device_info': 'android 14 (SDK 34)',
    });
    expect(androidSession.platform, 'Android');

    final iosSession = AccountSession.fromJson(<String, dynamic>{
      'id': 12,
      'device_info': 'iOS 18.1',
    });
    expect(iosSession.platform, 'iOS');
  });
}
