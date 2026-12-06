import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/app_theme.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/screens/settings_about_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_screen.dart';

Widget _wrapPhoneApp(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.themed(
        const UiSettingsState.defaults().visualTheme,
        Brightness.light,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ru'),
      home: child,
    ),
  );
}

void _expectFullyOpaque(WidgetTester tester, Finder target) {
  expect(target, findsAtLeastNWidgets(1));
  final Finder fades = find.ancestor(
    of: target.first,
    matching: find.byType(FadeTransition),
  );
  for (final FadeTransition fade in tester.widgetList<FadeTransition>(fades)) {
    expect(
      fade.opacity.value,
      closeTo(1.0, 0.001),
      reason: 'Expected ancestor FadeTransition to settle at opacity 1.0',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Settings visual regressions', () {
    testWidgets(
      'SettingsAboutScreen renders all 3 tabs with full opacity at rest',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrapPhoneApp(const SettingsAboutScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // Tab 0: What's new (either loaded release or fallback message)
        _expectFullyOpaque(tester, find.text('Что нового').first);
        final Finder aboutCard = find.byType(AnimatedSwitcher).first;
        _expectFullyOpaque(tester, aboutCard);

        // Tab 1: Documents
        await tester.tap(find.text('Документы').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        _expectFullyOpaque(
          tester,
          find.text('Сторонние лицензии и библиотеки'),
        );

        // Tab 2: Team
        await tester.tap(find.text('Команда').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        _expectFullyOpaque(tester, find.byType(AnimatedSwitcher).first);
      },
    );

    testWidgets(
      'SettingsAppearanceScreen lays out palette grid in >=4 columns and theme selector in 1 row',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapPhoneApp(const SettingsAppearanceScreen()),
        );
        await tester.pump(const Duration(milliseconds: 600));

        // Theme mode buttons must all sit on a single horizontal row.
        final double ySystem = tester.getCenter(find.text('Системная')).dy;
        final double yLight = tester.getCenter(find.text('Светлая')).dy;
        final double yDark = tester.getCenter(find.text('Тёмная')).dy;
        expect((ySystem - yLight).abs(), lessThan(4.0));
        expect((ySystem - yDark).abs(), lessThan(4.0));

        // Palette swatches must form a multi-column grid (>= 4 on row 1).
        final Finder strip = find.byKey(
          const ValueKey<String>('appearance-palette-strip'),
        );
        expect(strip, findsOneWidget);
        final Wrap wrap = tester.widget<Wrap>(strip);
        expect(wrap.children.length, greaterThanOrEqualTo(4));

        final List<double> tops = <double>[
          for (final Widget child in wrap.children)
            if (child.key != null)
              tester.getTopLeft(find.byKey(child.key!)).dy,
        ];
        final double firstRowTop = tops.first;
        final int firstRowCount = tops
            .where((double y) => (y - firstRowTop).abs() < 2.0)
            .length;
        expect(
          firstRowCount,
          greaterThanOrEqualTo(4),
          reason: 'Palette swatches should not stack into 1 column',
        );
      },
    );
  });
}
