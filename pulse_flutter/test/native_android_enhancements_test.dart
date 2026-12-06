import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/services/background_service.dart';
import 'package:pulse_flutter/core/services/push_notification_service.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/utils/system_utils.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_codec.dart';
import 'package:pulse_flutter/widgets/chat/spoiler_particle_text.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  _FakeSecureStorage(this._data);
  final Map<String, String> _data;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => _data[key];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const systemChannel = MethodChannel('app.niosmess/system');
  const daemonChannel = MethodChannel('app.niosmess/daemon');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(systemChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(daemonChannel, null);
  });

  group('Ordinary E2EE notification decryption vs Secret Chat redaction', () {
    test(
      'decrypts ordinary E2EE notification preview when isSecret is false',
      () async {
        final sender = OrdinaryKeys.create(101);
        final recipient = OrdinaryKeys.create(202);
        final recipientPub = await recipient.public();
        final packet = await OrdinaryCodec.encrypt(
          sender,
          recipientPub,
          55,
          <String, dynamic>{'text': 'Привет, уведомление расшифровано!'},
        );

        final storage = _FakeSecureStorage(<String, String>{
          'niosmess.ordinary.202.active_prefix': 'niosmess.ordinary.202.v1',
          'niosmess.ordinary.202.v1.keys': jsonEncode(<String, dynamic>{
            'keys': recipient.secret(),
            'old': const <dynamic>[],
          }),
        });

        final strings = lookupAppLocalizations(const Locale('ru'));
        final decrypted =
            await PushNotificationService.decryptOrdinaryPreviewForNotification(
              <String, dynamic>{
                'chat_id': '55',
                'sender_id': '101',
                'is_secret': 'false',
                'body': 'New secret message',
                'e2ee_content': packet,
              },
              accountId: 202,
              isSecret: false,
              preview: true,
              strings: strings,
              storage: storage,
            );
        expect(decrypted, 'Привет, уведомление расшифровано!');

        // Double Ratchet secret chat MUST NEVER decrypt notification preview
        final redacted =
            await PushNotificationService.decryptOrdinaryPreviewForNotification(
              <String, dynamic>{
                'chat_id': '55',
                'sender_id': '101',
                'is_secret': 'true',
                'body': 'New secret message',
                'e2ee_content': packet,
              },
              accountId: 202,
              isSecret: true,
              preview: true,
              strings: strings,
              storage: storage,
            );
        expect(redacted, isNull);

        // Respects user show-preview = false setting
        final hiddenByPref =
            await PushNotificationService.decryptOrdinaryPreviewForNotification(
              <String, dynamic>{
                'chat_id': '55',
                'sender_id': '101',
                'is_secret': 'false',
                'body': 'New secret message',
                'e2ee_content': packet,
              },
              accountId: 202,
              isSecret: false,
              preview: false,
              strings: strings,
              storage: storage,
            );
        expect(hiddenByPref, isNull);
      },
    );
  });

  group('Native Android HD haptics, shortcuts, per-app locale & actions', () {
    test('routes HD haptics, shortcuts and per-app locale on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(systemChannel, (MethodCall call) async {
            calls.add(call);
            if (call.method == 'getAppLocale') return 'ru';
            return true;
          });

      HapticService.confirm();
      HapticService.reject();
      HapticService.gestureStart();
      HapticService.gestureThreshold();
      HapticService.segmentTick();
      await Future<void>.delayed(Duration.zero);

      final hapticTypes = calls
          .where((c) => c.method == 'performHaptic')
          .map((c) => (c.arguments as Map)['type'])
          .toList();
      expect(
        hapticTypes,
        containsAll(<String>[
          'confirm',
          'reject',
          'gestureStart',
          'gestureThreshold',
          'segmentTick',
        ]),
      );

      await SystemUtils.updateChatShortcuts(<Map<String, Object?>>[
        <String, Object?>{'chatId': 12, 'title': 'Alice', 'isSecret': false},
      ]);
      await SystemUtils.clearChatShortcuts();
      await SystemUtils.setAppLocale('ru');
      final locale = await SystemUtils.getAppLocale();
      expect(locale, 'ru');

      expect(calls.any((c) => c.method == 'updateChatShortcuts'), isTrue);
      expect(calls.any((c) => c.method == 'clearChatShortcuts'), isTrue);
      expect(calls.any((c) => c.method == 'setAppLocale'), isTrue);
    });

    test('consumes pending native notification inline-reply & mark-read', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(daemonChannel, (MethodCall call) async {
            if (call.method == 'consumePendingNotificationActions') {
              return <Map<Object?, Object?>>[
                <Object?, Object?>{
                  'type': 'reply',
                  'chat_id': 42,
                  'text': 'Ок, уже иду!',
                },
                <Object?, Object?>{'type': 'mark_read', 'chat_id': 77},
              ];
            }
            return null;
          });

      final actions =
          await BackgroundService.consumePendingNotificationActions();
      expect(actions, hasLength(2));
      expect(actions.first['type'], 'reply');
      expect(actions.first['chat_id'], 42);
      expect(actions.first['text'], 'Ок, уже иду!');
      expect(actions.last['type'], 'mark_read');
      expect(actions.last['chat_id'], 77);
    });

    test('updates Material You widgets, privacy blur & TelecomManager', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(systemChannel, (MethodCall call) async {
            calls.add(call);
            return true;
          });

      await SystemUtils.setRecentsPrivacyBlur(true);
      await SystemUtils.updateHomeWidgets(
        chats: const <Map<String, Object?>>[
          <String, Object?>{
            'chatId': 10,
            'title': 'Алиса',
            'preview': 'Привет!',
            'unread': 2,
            'isSecret': false,
          },
        ],
        totalUnread: 2,
        useSystemColors: true,
      );
      await SystemUtils.clearHomeWidgets();
      await SystemUtils.reportTelecomIncomingCall(
        roomId: 'room-1',
        callerName: 'Алиса',
        isVideo: true,
      );
      await SystemUtils.reportTelecomCallActive('room-1');
      await SystemUtils.reportTelecomEndCall('room-1');

      final methods = calls.map((c) => c.method).toList();
      expect(
        methods,
        containsAll(<String>[
          'setRecentsPrivacyBlur',
          'updateHomeWidgets',
          'clearHomeWidgets',
          'telecomIncomingCall',
          'telecomCallActive',
          'telecomEndCall',
        ]),
      );
    });
  });

  group('SpoilerParticleText (||spoiler||)', () {
    test('parses spoiler and non-spoiler segments accurately', () {
      expect(SpoilerParticleText.containsSpoiler('обычный текст'), isFalse);
      expect(SpoilerParticleText.containsSpoiler('смотри ||секрет|| ок'), isTrue);

      final segments = SpoilerParticleText.splitSegments(
        'начало ||спойлер 1|| середина ||спойлер 2|| конец',
      );
      expect(segments, hasLength(5));
      expect(segments[0].text, 'начало ');
      expect(segments[0].isSpoiler, isFalse);
      expect(segments[1].text, 'спойлер 1');
      expect(segments[1].isSpoiler, isTrue);
      expect(segments[2].text, ' середина ');
      expect(segments[2].isSpoiler, isFalse);
      expect(segments[3].text, 'спойлер 2');
      expect(segments[3].isSpoiler, isTrue);
      expect(segments[4].text, ' конец');
      expect(segments[4].isSpoiler, isFalse);
    });
  });
}
