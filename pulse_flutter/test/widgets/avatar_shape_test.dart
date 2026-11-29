import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/screens/settings_appearance_shape_screen.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/settings/settings_hero_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings held at a fixed shape, so a widget test does not need the disk.
class _FixedSettings extends UiSettingsNotifier {
  _FixedSettings(this.initial);

  final UiSettingsState initial;

  @override
  UiSettingsState build() => initial;
}

ShapeBorder _avatarOutline(WidgetTester tester, Finder avatar) {
  final DecoratedBox box = tester.widget<DecoratedBox>(
    find.descendant(of: avatar, matching: find.byType(DecoratedBox)).first,
  );
  return (box.decoration as ShapeDecoration).shape;
}

Widget _avatarHarness({
  required UiSettingsState settings,
  AvatarShape? pinned,
}) => ProviderScope(
  overrides: [uiSettingsProvider.overrideWith(() => _FixedSettings(settings))],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ru'),
    home: Scaffold(
      body: Center(
        child: PulseAvatar(name: 'Анна Петрова', radius: 24, shape: pinned),
      ),
    ),
  ),
);

void main() {
  group('PulseAvatar outline', () {
    testWidgets('follows the setting: a circle by default', (tester) async {
      await tester.pumpWidget(
        _avatarHarness(settings: const UiSettingsState.defaults()),
      );
      await tester.pump();

      final Finder avatar = find.byType(PulseAvatar);
      expect(
        find.descendant(of: avatar, matching: find.text('АП')),
        findsOneWidget,
      );
      expect(_avatarOutline(tester, avatar), isA<CircleBorder>());
    });

    testWidgets('follows the setting: a rounded square when chosen', (
      tester,
    ) async {
      await tester.pumpWidget(
        _avatarHarness(
          settings: const UiSettingsState.defaults().copyWith(
            avatarShape: AvatarShape.squircle,
          ),
        ),
      );
      await tester.pump();

      final Finder avatar = find.byType(PulseAvatar);
      final ShapeBorder outline = _avatarOutline(tester, avatar);
      expect(outline, isA<RoundedSuperellipseBorder>());
      expect(
        (outline as RoundedSuperellipseBorder).borderRadius.resolve(null),
        AvatarShape.squircle.borderRadiusFor(48),
      );
    });

    testWidgets('a screen that draws a ring can pin the circle', (
      tester,
    ) async {
      await tester.pumpWidget(
        _avatarHarness(
          settings: const UiSettingsState.defaults().copyWith(
            avatarShape: AvatarShape.squircle,
          ),
          pinned: AvatarShape.circle,
        ),
      );
      await tester.pump();

      expect(
        _avatarOutline(tester, find.byType(PulseAvatar)),
        isA<CircleBorder>(),
      );
    });
  });

  group('the avatar shape control', () {
    testWidgets('picking the rounded square redraws the hero', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final SharedPreferences? previousPrefs = UiSettingsNotifier.cachedPrefs;
      UiSettingsNotifier.cachedPrefs = prefs;
      addTearDown(() => UiSettingsNotifier.cachedPrefs = previousPrefs);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ru'),
            home: const Scaffold(
              body: SettingsAppearanceShapeScreen(isEmbedded: true),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Форма аватаров'), findsOneWidget);
      final Finder heroAvatar = find.descendant(
        of: find.byType(SettingsHeroCard),
        matching: find.byType(PulseAvatar),
      );
      expect(_avatarOutline(tester, heroAvatar), isA<CircleBorder>());

      await tester.tap(find.text('Скруглённый квадрат'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(SettingsAppearanceShapeScreen)),
      );
      expect(
        container.read(uiSettingsProvider).avatarShape,
        AvatarShape.squircle,
      );
      expect(
        _avatarOutline(tester, heroAvatar),
        isA<RoundedSuperellipseBorder>(),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the page fits a phone without overflow at either shape', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final SharedPreferences? previousPrefs = UiSettingsNotifier.cachedPrefs;
      UiSettingsNotifier.cachedPrefs = prefs;
      addTearDown(() => UiSettingsNotifier.cachedPrefs = previousPrefs);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ru'),
            home: const Scaffold(
              body: SettingsAppearanceShapeScreen(isEmbedded: true),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Скруглённый квадрат'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  });
}
