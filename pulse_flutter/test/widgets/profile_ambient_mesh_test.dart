import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/widgets/profile/profile_ambient_mesh.dart';

void main() {
  group('ProfileAmbientMesh', () {
    testWidgets('renders smoothly in light and dark themes', (
      WidgetTester tester,
    ) async {
      for (final Brightness brightness in Brightness.values) {
        final ColorScheme scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: brightness,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(colorScheme: scheme, useMaterial3: true),
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 280,
                child: ProfileAmbientMesh(scheme: scheme),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(ProfileAmbientMesh), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('stops ticking when reduceMotion is enabled', (
      WidgetTester tester,
    ) async {
      final ColorScheme scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF0EA5E9),
        brightness: Brightness.dark,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme, useMaterial3: true),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: SizedBox(
                width: 360,
                height: 280,
                child: ProfileAmbientMesh(scheme: scheme),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      expect(find.byType(ProfileAmbientMesh), findsOneWidget);
    });

    testWidgets('collapses when intensity is zero', (
      WidgetTester tester,
    ) async {
      final ColorScheme scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF22C55E),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme, useMaterial3: true),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 280,
              child: ProfileAmbientMesh(scheme: scheme, intensity: 0.0),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(ProfileAmbientMesh),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });
}
