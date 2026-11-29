import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AvatarShape geometry', () {
    test('a circle rounds with half the edge, a squircle with less', () {
      expect(AvatarShape.circle.cornerRadius(48), 24);
      expect(AvatarShape.squircle.cornerRadius(48), closeTo(16.32, 0.001));
      expect(
        AvatarShape.squircle.cornerRadius(48),
        lessThan(AvatarShape.circle.cornerRadius(48)),
      );
    });

    test('the outline is a circle or a rounded superellipse', () {
      expect(AvatarShape.circle.borderFor(48), isA<CircleBorder>());
      final ShapeBorder squircle = AvatarShape.squircle.borderFor(
        48,
        side: const BorderSide(width: 2),
      );
      expect(squircle, isA<RoundedSuperellipseBorder>());
      expect(
        (squircle as RoundedSuperellipseBorder).borderRadius.resolve(null),
        AvatarShape.squircle.borderRadiusFor(48),
      );
      expect(squircle.side.width, 2);
    });

    test('photos are clipped by the outline of the chosen shape', () {
      const Widget content = SizedBox.square(dimension: 48);
      final Widget circle = AvatarShape.circle.clip(content, 48);
      expect(circle, isA<ClipOval>());

      final Widget squircle = AvatarShape.squircle.clip(content, 48);
      expect(squircle, isA<ClipPath>());
      final ShapeBorderClipper clipper = (squircle as ClipPath).clipper!
          as ShapeBorderClipper;
      expect(clipper.shape, isA<RoundedSuperellipseBorder>());
    });
  });

  group('the avatar shape setting', () {
    late SharedPreferences prefs;
    late ProviderContainer container;
    SharedPreferences? previousPrefs;

    setUp(() async {
      previousPrefs = UiSettingsNotifier.cachedPrefs;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      UiSettingsNotifier.cachedPrefs = prefs;
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
      UiSettingsNotifier.cachedPrefs = previousPrefs;
    });

    test('defaults to the circle the app shipped with', () {
      expect(
        container.read(uiSettingsProvider).avatarShape,
        AvatarShape.circle,
      );
    });

    test('a chosen shape is stored and read back', () async {
      container
          .read(uiSettingsProvider.notifier)
          .setAvatarShape(AvatarShape.squircle);
      expect(
        container.read(uiSettingsProvider).avatarShape,
        AvatarShape.squircle,
      );
      await pumpEventQueue();
      expect(prefs.getString('ui.avatarShape'), 'squircle');
      expect(
        UiSettingsNotifier.readFromPrefs(prefs).avatarShape,
        AvatarShape.squircle,
      );
    });

    test('an unknown stored value falls back to the circle', () async {
      await prefs.setString('ui.avatarShape', 'hexagon');
      expect(
        UiSettingsNotifier.readFromPrefs(prefs).avatarShape,
        AvatarShape.circle,
      );
    });

    test('resetting the settings returns avatars to circles', () async {
      container
          .read(uiSettingsProvider.notifier)
          .setAvatarShape(AvatarShape.squircle);
      await pumpEventQueue();
      expect(prefs.containsKey('ui.avatarShape'), isTrue);

      await container.read(uiSettingsProvider.notifier).resetAll();
      expect(
        container.read(uiSettingsProvider).avatarShape,
        AvatarShape.circle,
      );
      expect(prefs.containsKey('ui.avatarShape'), isFalse);
    });
  });
}
