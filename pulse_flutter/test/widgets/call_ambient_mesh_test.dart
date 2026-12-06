import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/widgets/calls/call_ambient_mesh.dart';

void main() {
  group('CallAmbientMesh', () {
    testWidgets('renders smoothly in idle, speaking, and reconnecting states', (
      WidgetTester tester,
    ) async {
      final ColorScheme scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF6750A4),
        brightness: Brightness.dark,
      );

      Widget buildApp({bool speaking = false, bool reconnecting = false}) =>
          MaterialApp(
            home: Scaffold(
              body: CallAmbientMesh(
                scheme: scheme,
                isSpeaking: speaking,
                isReconnecting: reconnecting,
                child: const Center(child: Text('Active Call')),
              ),
            ),
          );

      await tester.pumpWidget(buildApp());
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Active Call'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(buildApp(speaking: true));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(buildApp(reconnecting: true));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
    });

    testWidgets('stops ambient ticker cleanly under reduceMotion', (
      WidgetTester tester,
    ) async {
      final ColorScheme scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFF006C5B),
        brightness: Brightness.dark,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: CallAmbientMesh(
                scheme: scheme,
                isSpeaking: true,
                child: const Center(child: Text('Reduced Motion Call')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reduced Motion Call'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
