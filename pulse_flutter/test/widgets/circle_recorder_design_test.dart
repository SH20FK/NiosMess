import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/screens/circle_video_recorder_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const MethodChannel _cameraChannel = MethodChannel('plugins.flutter.io/camera');
const MethodChannel _permissionChannel = MethodChannel(
  'flutter.baseflow.com/permissions/methods',
);

const List<Map<String, Object?>> _frontCameraOnly = <Map<String, Object?>>[
  <String, Object?>{
    'name': 'fixture',
    'lensFacing': 'front',
    'sensorOrientation': 90,
  },
];

/// Plugs the legacy camera channel and the permission channel the recorder
/// talks to, so a test can drive grants, denials and platform errors.
class _RecorderHarness {
  _RecorderHarness(this.tester);

  /// Each harness gets its own camera id so a listener left behind by a
  /// failed `initialize` never receives another test's events.
  static int _nextCameraId = 1;
  final int cameraId = _nextCameraId++;

  /// Ids handed to the plugin by `create`. Every controller instance across
  /// every test gets a fresh global id, so a late camera event from a finished
  /// test can never complete a completer of a later one.
  final Set<int> _announced = <int>{};

  final WidgetTester tester;

  /// One entry per `requestPermissions` call, in request order.
  final List<List<int>> permissionRequests = <List<int>>[];

  bool permissionGranted = true;
  bool camerasFail = false;
  bool initializeDenied = false;

  Future<void> install() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _cameraChannel,
      (MethodCall call) async {
        switch (call.method) {
          case 'availableCameras':
            if (camerasFail) {
              throw PlatformException(code: 'cameraUnavailable');
            }
            return _frontCameraOnly;
          case 'create':
            return <String, Object?>{'cameraId': _nextCameraId++};
          case 'initialize':
            if (initializeDenied) {
              throw PlatformException(
                code: 'CameraAccessDeniedWithoutPrompt',
                message: 'Camera access is denied',
              );
            }
            final Object? args = call.arguments;
            final int initializedId = args is Map
                ? (args['cameraId'] as num?)?.toInt() ?? cameraId
                : cameraId;
            if (_announced.add(initializedId)) {
              scheduleMicrotask(() {
                tester.binding.defaultBinaryMessenger.handlePlatformMessage(
                  'flutter.io/cameraPlugin/camera$initializedId',
                  const StandardMethodCodec().encodeMethodCall(
                    const MethodCall('initialized', <String, Object?>{
                      'previewWidth': 640.0,
                      'previewHeight': 480.0,
                      'exposureMode': 'auto',
                      'exposurePointSupported': false,
                      'focusMode': 'auto',
                      'focusPointSupported': false,
                    }),
                  ),
                  (_) {},
                );
              });
            }
            return <String, Object?>{};
          default:
            return null;
        }
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _permissionChannel,
      (MethodCall call) async {
        if (call.method != 'requestPermissions') {
          throw StateError('Unexpected permission operation: ${call.method}');
        }
        final List<int> values = List<int>.from(call.arguments as List);
        permissionRequests.add(values);
        return <int, int>{
          for (final int value in values) value: permissionGranted ? 1 : 0,
        };
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _cameraChannel,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _permissionChannel,
        null,
      );
    });
  }

  Future<void> pumpRecorder({
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
  }) async {
    // The narrow test surface matches the MediaQuery the screen reads, so the
    // failure card really lays out inside the viewport.
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: locale,
          theme: ThemeData(useMaterial3: true, brightness: brightness),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: const CircleVideoRecorderScreen(),
          ),
        ),
      ),
    );
    await settleCameraInit();
  }

  /// Lets permissions, camera init and the scrim animation finish.
  ///
  /// `pumpAndSettle` is unusable here: the loading indicator animates until
  /// the preview exists.
  Future<void> settleCameraInit() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  }

  AppLocalizations get l10n =>
      tester.element(find.byType(CircleVideoRecorderScreen)).l10n;

  /// Scrolls the failure card into reach on the narrow test surface, then taps
  /// the retry action.
  Future<void> tapRetry() async {
    final Finder retry = find.byKey(
      const ValueKey<String>('circle_recorder_retry'),
    );
    await tester.ensureVisible(retry);
    await tester.pump();
    await tester.tap(retry);
  }
}

void main() {
  for (final brightness in Brightness.values) {
    for (final locale in [const Locale('en'), const Locale('ru')]) {
      testWidgets('circle recorder fits narrow screen: $brightness $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final harness = _RecorderHarness(tester);
        await harness.install();
        await harness.pumpRecorder(locale: locale, brightness: brightness);

        expect(tester.takeException(), isNull);
        final context = tester.element(find.byType(CircleVideoRecorderScreen));
        expect(find.text(context.l10n.mediaFrontCamera), findsOneWidget);
        expect(find.byTooltip(context.l10n.mediaRecordStart), findsOneWidget);
        expect(
          find.byTooltip(context.l10n.mediaViewerFlipCamera),
          findsOneWidget,
        );
        expect(
          find.byTooltip(MaterialLocalizations.of(context).closeButtonTooltip),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip(context.l10n.mediaRecordStart));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byTooltip(context.l10n.mediaRecordStop), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }
  }

  testWidgets('recorder asks for microphone and camera before the preview', (
    tester,
  ) async {
    final harness = _RecorderHarness(tester);
    await harness.install();
    await harness.pumpRecorder();

    expect(harness.permissionRequests, <List<int>>[
      <int>[Permission.microphone.value],
      <int>[Permission.camera.value],
    ]);
    expect(find.text(harness.l10n.mediaFrontCamera), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('circle_recorder_failure')),
      findsNothing,
    );
  });

  testWidgets('denied permission keeps the screen open with a retry action', (
    tester,
  ) async {
    final harness = _RecorderHarness(tester);
    harness.permissionGranted = false;
    await harness.install();
    await harness.pumpRecorder();

    expect(
      find.byKey(const ValueKey<String>('circle_recorder_failure')),
      findsOneWidget,
    );
    expect(
      find.text(harness.l10n.mediaCircleCameraPermissionTitle),
      findsOneWidget,
    );
    expect(
      find.text(harness.l10n.mediaCircleCameraPermissionBody),
      findsOneWidget,
    );
    expect(
      find.text(harness.l10n.mediaCircleCameraUnavailableTitle),
      findsNothing,
    );
    // The route is still there and no dead record button is offered.
    expect(find.byType(CircleVideoRecorderScreen), findsOneWidget);
    expect(find.byTooltip(harness.l10n.mediaRecordStart), findsNothing);
    expect(tester.takeException(), isNull);

    // Granting in settings and retrying brings the preview back.
    harness.permissionGranted = true;
    await harness.tapRetry();
    await harness.settleCameraInit();

    expect(
      find.byKey(const ValueKey<String>('circle_recorder_failure')),
      findsNothing,
    );
    expect(find.text(harness.l10n.mediaFrontCamera), findsOneWidget);
    expect(find.byTooltip(harness.l10n.mediaRecordStart), findsOneWidget);
  });

  testWidgets(
    'camera-reported denial shows the permission reason, not a close',
    (tester) async {
      final harness = _RecorderHarness(tester);
      harness.initializeDenied = true;
      await harness.install();
      await harness.pumpRecorder();

      expect(find.byType(CircleVideoRecorderScreen), findsOneWidget);
      expect(
        find.text(harness.l10n.mediaCircleCameraPermissionTitle),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failure card fits 320dp at 200 percent text in RU and EN', (
    tester,
  ) async {
    for (final locale in [const Locale('en'), const Locale('ru')]) {
      final harness = _RecorderHarness(tester);
      harness.permissionGranted = false;
      await harness.install();
      await harness.pumpRecorder(locale: locale);

      expect(tester.takeException(), isNull);
      expect(
        find.text(harness.l10n.mediaCircleCameraPermissionBody),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('circle_recorder_retry')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('camera failure reports the unavailable reason and recovers', (
    tester,
  ) async {
    final harness = _RecorderHarness(tester);
    harness.camerasFail = true;
    await harness.install();
    await harness.pumpRecorder();

    expect(find.byType(CircleVideoRecorderScreen), findsOneWidget);
    expect(
      find.text(harness.l10n.mediaCircleCameraUnavailableTitle),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('circle_recorder_failure')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    harness.camerasFail = false;
    await harness.tapRetry();
    await harness.settleCameraInit();

    expect(
      find.byKey(const ValueKey<String>('circle_recorder_failure')),
      findsNothing,
    );
    expect(find.text(harness.l10n.mediaFrontCamera), findsOneWidget);
  });
}
