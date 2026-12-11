import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:open_file/open_file.dart';
import 'package:pulse_flutter/router/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pulse_flutter/core/notifications/notification_event.dart';
import 'package:pulse_flutter/core/notifications/notification_web_bridge.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/providers/notification_preferences_provider.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_codec.dart';
import 'package:pulse_flutter/core/storage/secure_storage.dart';

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // Data-only messages need manual local notification display
  if (message.notification != null) return;
  await PushNotificationService.showLocalNotification(message.data);
}

class PushNotificationService {
  static const String kVapidKey =
      'BKSYxeF_VSU0itkdSfWOKu6t6fn7bw4Kleb-hwnRn57lg0qj-VFAAGeLHVlO1Xg5KG0F2o43vQgBZBrHNv3Eu2w';

  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static StreamSubscription<RemoteMessage>? _openedAppSubscription;
  static final _messages = StreamController<Map<String, dynamic>>.broadcast();
  static Stream<Map<String, dynamic>> get messages => _messages.stream;
  static int? _accountId;
  static bool _routingReady = false;
  static final deviceRegistered = ValueNotifier<bool>(false);
  static final _handledClicks = <String>{};

  /// Foreground conversation threads (one per chat) so a chat's system
  /// notification renders as an expanding MessagingStyle conversation and new
  /// messages replace the previous notification instead of stacking.
  static final Map<int, List<Message>> _conversationThreads = {};

  /// Stable per-chat notification id: read receipts cancel by this id, and any
  /// replacement post overwrites the previous notification for that chat.
  static int chatNotificationId(int chatId) =>
      0x40000000 | (chatId & 0x3FFFFFFF);

  /// Stable per-room call notification id: cancelling an ended room can never
  /// erase a newer incoming call from a different room.
  static int callNotificationId(String roomId) =>
      notificationSystemId('call:$roomId');

  static bool get supportsPush =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  static bool get isForeground =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  static Future<void> configureAccount(
    int? account, {
    bool ready = true,
  }) async {
    if (_accountId != account) deviceRegistered.value = false;
    _accountId = account;
    _routingReady = ready && account != null;
    final prefs = await SharedPreferences.getInstance();
    if (account == null) {
      await prefs.remove('notifications.active_account');
    } else {
      await prefs.setInt('notifications.active_account', account);
    }
    if (_accountId != account) return;
    if (!kIsWeb && !(prefs.getBool('ui.notifications') ?? true)) {
      try {
        await _local.cancelAll();
      } catch (_) {}
    }
    await syncNotificationWorker({
      'account_id': account,
      'enabled': account != null && (prefs.getBool('ui.notifications') ?? true),
      'preferences': {
        ...jsonDecode(
          prefs.getString('notification_preferences_$account') ?? '{}',
        ),
        'muted_chat_ids': prefs
            .getKeys()
            .where(
              (key) =>
                  key.startsWith('chat_notifications_muted_${account}_') &&
                  prefs.getBool(key) == true,
            )
            .map((key) => int.tryParse(key.split('_').last))
            .whereType<int>()
            .toList(),
      },
      'locale':
          prefs.getString('ui.localeCode') ??
          WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    }).catchError((Object _) {
      debugPrint('[Push] WORKER_SETTINGS_UNAVAILABLE');
    });
    if (_routingReady) checkAndHandlePendingNotification();
  }

  static Future<void> clearAccount() async {
    _routingReady = false;
    _accountId = null;
    _currentChatId = null;
    _conversationThreads.clear();
    pendingNotificationData = null;
    _pendingLocalResponse = null;
    await configureAccount(null);
    if (!kIsWeb) {
      try {
        await _local.cancelAll();
      } catch (_) {}
    }
  }

  static Future<AppLocalizations> _strings() async {
    final prefs = await SharedPreferences.getInstance();
    final language =
        prefs.getString('ui.localeCode') ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return lookupAppLocalizations(
      Locale(language.startsWith('ru') ? 'ru' : 'en'),
    );
  }

  static int? _currentChatId;
  static void Function(int?)? onCurrentChatChanged;
  static Completer<void>? _firebaseBootstrap;
  static final _incomingCalls =
      StreamController<Map<String, dynamic>>.broadcast();

  /// FCM and notification taps enter the same call flow as WebSocket pushes.
  static Stream<Map<String, dynamic>> get incomingCalls =>
      _incomingCalls.stream;

  static FlutterLocalNotificationsPlugin get localNotifications => _local;
  static int? get currentChatId => _currentChatId;

  /// Claims [chatId] as the chat on screen, or releases the claim with `null`.
  ///
  /// The chat screen calls this once from `attach()`, so a non-null claim is
  /// the "the conversation just opened" edge. That edge also clears the chat's
  /// posted system notification right away: the only other cancel came back
  /// from the server (`mark_read` → `chat_read`), so a slow, retried or failed
  /// receipt left a notification for a conversation the user had already
  /// opened sitting on the lock screen (N-32). The receipt is still the
  /// screen's job — this is purely the local copy.
  static void setCurrentChat(int? chatId) {
    _currentChatId = chatId;
    onCurrentChatChanged?.call(chatId);
    if (chatId != null) unawaited(cancelChatNotificationOnOpen(chatId));
  }

  /// Called before runApp; auth and permission UX can then safely overlap the
  /// first frame with Firebase startup without touching an uninitialized app.
  static void prepareDeferredFirebase() {
    _firebaseBootstrap ??= Completer<void>();
  }

  static void finishDeferredFirebase() {
    final bootstrap = _firebaseBootstrap;
    if (bootstrap != null && !bootstrap.isCompleted) bootstrap.complete();
  }

  static Future<bool> requestPermission() async {
    try {
      await _firebaseBootstrap?.future;
      final NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('[Push] PERMISSION_UNAVAILABLE');
      return false;
    }
  }

  /// Null when the status cannot be read, which is not the same as a refusal.
  static Future<bool?> permissionState() async {
    try {
      await _firebaseBootstrap?.future;
      final NotificationSettings settings = await _fcm
          .getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isPermissionGranted() async =>
      await permissionState() ?? false;

  static bool _shouldIgnorePush(
    String title,
    String body, {
    bool isCall = false,
  }) {
    final String cleanTitle = title.trim().toLowerCase();
    final String cleanBody = body.trim().toLowerCase();
    if (cleanTitle == 'new activity' || cleanBody == 'new activity') {
      return true;
    }
    // If not a call and body is empty, ignore to prevent phantom notifications
    if (!isCall && cleanBody.isEmpty) {
      return true;
    }
    return false;
  }

  /// Keeps activity copy intact when the message-content preview preference is
  /// disabled; that preference is not a blanket "hide all notifications" mode.
  /// The body follows the app locale, not a payload key the server does not
  /// send for activity events.
  static String? _localizedActivityBody(
    NotificationEvent event,
    AppLocalizations strings,
  ) {
    final String? actor = event.data['actor_name']?.toString();
    if (actor == null || actor.isEmpty) return null;
    return switch (event.type) {
      'post_like' => '$actor · ${strings.noticePostLike}',
      'post_comment' => '$actor · ${strings.noticePostComment}',
      _ => null,
    };
  }

  static String? _mediaLabelFromPayload(
    Map<String, dynamic>? data,
    AppLocalizations strings,
  ) {
    if (data == null) return null;
    final bool isRu = strings.localeName.startsWith('ru');
    final String rawType =
        (data['msg_type'] ??
                data['message_type'] ??
                data['media_type'] ??
                data['upload_type'] ??
                data['attachment_type'] ??
                data['mime_type'] ??
                data['type'])
            ?.toString()
            .trim()
            .toLowerCase() ??
        '';
    if (data['sticker_id'] != null ||
        data['sticker'] != null ||
        rawType == 'sticker') {
      return isRu ? 'Стикер' : 'Sticker';
    }
    if (rawType == 'video_note' || rawType == 'circle') {
      return isRu ? 'Видеосообщение' : 'Video message';
    }
    if (rawType == 'voice' || rawType == 'ptt') {
      return isRu ? 'Голосовое сообщение' : 'Voice message';
    }
    if (rawType == 'image' ||
        rawType == 'photo' ||
        rawType.startsWith('image/')) {
      return isRu ? 'Фото' : 'Photo';
    }
    if (rawType == 'video' || rawType.startsWith('video/')) {
      return isRu ? 'Видео' : 'Video';
    }
    if (rawType == 'audio' || rawType.startsWith('audio/')) {
      return isRu ? 'Аудио' : 'Audio';
    }
    if (rawType == 'file' ||
        rawType == 'document' ||
        data['file_name'] != null ||
        data['media_name'] != null) {
      final String name = (data['file_name'] ?? data['media_name'] ?? '')
          .toString()
          .trim();
      if (name.isNotEmpty) {
        return isRu ? 'Файл: $name' : 'File: $name';
      }
      return isRu ? 'Файл' : 'File';
    }
    if (data['upload_id'] != null ||
        data['attachment'] != null ||
        data['media'] != null ||
        data['media_url'] != null) {
      return strings.noticeSentMediaFile;
    }
    return null;
  }

  static bool _isGenericBodyLiteral(String raw) {
    final String normalized = raw.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == 'new secret message' ||
        normalized == 'encrypted message' ||
        normalized == 'new message' ||
        normalized == 'новое сообщение' ||
        normalized == 'зашифрованное сообщение';
  }

  /// Server pushes carry English generic bodies for both secret and ordinary
  /// E2EE chats (`chat_handler.py:1212-1220`, `ws_manager.py:2827-2834`), and
  /// only `is_secret` tells them apart. Translate those literals; a body that
  /// is already real content passes through untouched.
  static String _localizedPushBody(
    String body, {
    required bool isSecret,
    required bool preview,
    required AppLocalizations strings,
    Map<String, dynamic>? data,
  }) {
    if (isSecret) return strings.noticeNewSecretMessage;
    if (!preview) return strings.noticeNewMessage;
    final String raw = body.trim();
    final String normalized = raw.toLowerCase();
    if (_isGenericBodyLiteral(raw)) {
      if (data != null) {
        for (final key in const ['preview', 'text', 'message', 'content']) {
          final candidate = data[key]?.toString().trim() ?? '';
          if (candidate.isNotEmpty && !_isGenericBodyLiteral(candidate)) {
            return candidate;
          }
        }
        final mediaLabel = _mediaLabelFromPayload(data, strings);
        if (mediaLabel != null) return mediaLabel;
      }
      return strings.noticeNewMessage;
    }
    if (normalized == 'sent a media file') {
      return _mediaLabelFromPayload(data, strings) ??
          strings.noticeSentMediaFile;
    }
    return body;
  }

  /// Decrypts an Ordinary E2EE packet (`e2ee_content` / `packet`) from a push
  /// payload so notifications in the shade show real text for ordinary E2EE
  /// chats while Double Ratchet secret chats (`isSecret == true`) stay
  /// strictly redacted.
  static Future<String?> decryptOrdinaryPreviewForNotification(
    Map<String, dynamic> data, {
    required int accountId,
    required bool isSecret,
    required bool preview,
    required AppLocalizations strings,
    FlutterSecureStorage? storage,
  }) async {
    if (isSecret || !preview || accountId <= 0) return null;
    final rawPacket = (data['e2ee_content'] ?? data['e2eeContent'] ?? data['packet'])
        ?.toString()
        .trim();
    if (rawPacket == null || rawPacket.isEmpty) return null;

    final secure = storage ?? defaultSecureStorage;
    try {
      final prefix =
          await secure.read(key: 'niosmess.ordinary.$accountId.active_prefix') ??
          'niosmess.ordinary.$accountId.v1';
      final saved = await secure.read(key: '$prefix.keys');
      if (saved == null || saved.isEmpty) return null;
      final local = jsonDecode(saved);
      if (local is! Map) return null;
      final keyring = <String, OrdinaryKeys>{};
      final rawMain = local['keys'];
      if (rawMain is Map) {
        final mainKeys = OrdinaryKeys.fromJson(Map<String, dynamic>.from(rawMain));
        if (mainKeys.userId == accountId) {
          keyring[mainKeys.epoch] = mainKeys;
        }
      }
      final rawOld = local['old'];
      if (rawOld is List) {
        for (final item in rawOld) {
          if (item is Map) {
            final oldKeys = OrdinaryKeys.fromJson(Map<String, dynamic>.from(item));
            if (oldKeys.userId == accountId) {
              keyring[oldKeys.epoch] = oldKeys;
            }
          }
        }
      }
      if (keyring.isEmpty) return null;

      final chatId = int.tryParse(data['chat_id']?.toString() ?? '');
      final senderId = int.tryParse(
        (data['sender_id'] ?? data['senderId'] ?? data['from_user_id'])
                ?.toString() ??
            '',
      );
      final senderEd = (data['sender_ed'] ?? data['senderEd'])?.toString();
      final decrypted = await OrdinaryCodec.decryptNotificationPreview(
        keyring,
        rawPacket,
        chatId: chatId,
        senderId: senderId,
        senderEd: senderEd,
      );
      if (decrypted == null) return null;

      final rawText = (decrypted['text'] ?? decrypted['caption'])?.toString();
      if (rawText != null) {
        final clean = rawText.split('\n\u2063nios-interactive-v1:').first.trim();
        if (clean.isNotEmpty) {
          if (clean.length > 160) {
            return '${clean.substring(0, 160)}…';
          }
          return clean;
        }
      }
      final mediaLabel = _mediaLabelFromPayload(decrypted, strings);
      if (mediaLabel != null) {
        return mediaLabel;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static NotificationDetails _buildNotificationDetails({
    required String title,
    required String body,
    required bool isCall,
    bool isSecret = false,
    int? chatId,
    required AppLocalizations strings,
    bool sound = true,
    List<Message>? conversation,
  }) {
    final String channelId = isCall
        ? 'niosmess_calls'
        : sound
        ? 'niosmess_messages'
        : 'niosmess_messages_silent';
    final String channelName = isCall
        ? strings.noticeCallsChannel
        : strings.noticeMessagesChannel;

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: isCall
            ? strings.noticeCallsChannel
            : strings.noticeMessagesChannel,
        importance: isCall ? Importance.max : Importance.high,
        priority: isCall ? Priority.max : Priority.high,
        icon: 'ic_notification',
        // NiosMess brand forest (`brand/tokens.json`), exposed as
        // AppColors.brandForest; the theme seed is user-configurable.
        color: AppColors.brandForest,
        category: isCall
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message,
        styleInformation: isCall
            ? BigTextStyleInformation(body, contentTitle: title)
            : MessagingStyleInformation(
                const Person(name: 'NiosMess'),
                conversationTitle: title,
                messages:
                    conversation ??
                    [Message(body, DateTime.now(), Person(name: title))],
              ),
        timeoutAfter: isCall ? 60000 : null,
        // One notification per chat gets replaced on every new message, so it
        // must re-alert each time (onlyAlertOnce would mute the whole chat).
        onlyAlertOnce: false,
        groupKey: isCall ? 'niosmess_calls' : 'niosmess_chats',
        subText: isCall ? strings.noticeIncomingCall : null,
        enableLights: true,
        ledColor: AppColors.brandForest,
        ledOnMs: 1000,
        ledOffMs: 500,
        enableVibration: true,
        playSound: sound,
        silent: !sound,
        ticker: title,
        actions: isCall
            ? <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_accept',
                  strings.noticeAccept,
                  showsUserInterface: true,
                  contextual: true,
                ),
                AndroidNotificationAction(
                  'action_decline',
                  strings.noticeDecline,
                  showsUserInterface: true,
                  cancelNotification: true,
                  contextual: true,
                ),
              ]
            : (chatId != null && chatId > 0 && !isSecret)
            ? <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_reply',
                  strings.chatReply,
                  showsUserInterface: false,
                  cancelNotification: true,
                  inputs: <AndroidNotificationActionInput>[
                    AndroidNotificationActionInput(label: strings.chatReply),
                  ],
                ),
                AndroidNotificationAction(
                  'action_mark_read',
                  strings.localeName.startsWith('ru')
                      ? 'Прочитано'
                      : 'Mark as read',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ]
            : null,
        fullScreenIntent: isCall,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
        interruptionLevel: isCall
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
        threadIdentifier: chatId != null ? 'chat_$chatId' : 'general',
      ),
    );
  }

  static Future<void> showLocalNotification(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final account = prefs.getInt('notifications.active_account');
    final event = NotificationEvent.fromJson(data);
    if (account == null || !event.belongsTo(account)) return;
    if (event.isCancellation) {
      final room = data['room_id']?.toString();
      if (room != null) {
        final ended = {
          ...?prefs.getStringList('notifications.ended_calls'),
          room,
        }.toList();
        await prefs.setStringList(
          'notifications.ended_calls',
          ended.skip(ended.length > 128 ? ended.length - 128 : 0).toList(),
        );
      }
      await cancelCallNotification(roomId: data['room_id']?.toString());
      return;
    }
    if (event.isCall &&
        (prefs.getStringList('notifications.ended_calls') ?? []).contains(
          data['room_id']?.toString(),
        )) {
      return;
    }
    if (event.isReadReceipt) {
      if (event.chatId != null) await cancelChatNotification(event.chatId!);
      return;
    }
    if (event.expiredAt(DateTime.now())) return;
    final Map<String, dynamic> raw =
        jsonDecode(prefs.getString('notification_preferences_$account') ?? '{}')
            as Map<String, dynamic>;
    // One parser for the screen, the in-app gate and this background path.
    final NotificationPreferences options = NotificationPreferences.fromJson(
      raw,
    );
    final bool allowed = event.isCall
        ? options.calls
        : event.chatId != null
        ? options.messagesEnabledFor(data['chat_kind']?.toString())
        : options.activity;
    if (!(prefs.getBool('ui.notifications') ?? true) ||
        !allowed ||
        (event.chatId != null &&
            (prefs.getBool(
                  'chat_notifications_muted_${account}_${event.chatId}',
                ) ??
                false))) {
      return;
    }
    final strings = await _strings();
    final title = event.title;
    final bool isSecret = data['is_secret']?.toString() == 'true';
    final String? activityBody = _localizedActivityBody(event, strings);
    final String? decryptedOrdinaryBody = (!event.isCall && activityBody == null)
        ? await decryptOrdinaryPreviewForNotification(
            data,
            accountId: account,
            isSecret: isSecret,
            preview: options.preview,
            strings: strings,
          )
        : null;
    final String body = event.isCall
        ? strings.noticeIncomingCall
        : activityBody ??
              decryptedOrdinaryBody ??
              _localizedPushBody(
                event.body,
                isSecret: isSecret,
                preview: options.preview,
                strings: strings,
                data: data,
              );
    if (_shouldIgnorePush(title, body, isCall: event.isCall)) return;
    if (kIsWeb) return; // The FCM worker owns background web notifications.
    if (event.isCall && data['room_id'] != null) {
      await prefs.setString(
        'notifications.ringing_room',
        data['room_id'].toString(),
      );
    }
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
      final int? chatId = event.chatId;
      final String? callRoom = event.isCall
          ? data['room_id']?.toString()
          : null;
      final List<Message>? conversation;
      if (!event.isCall && chatId != null) {
        final thread = [
          ...?_conversationThreads[chatId],
          Message(body, DateTime.now(), Person(name: title)),
        ];
        conversation = thread.length > 8
            ? thread.sublist(thread.length - 8)
            : thread;
        _conversationThreads[chatId] = conversation;
      } else {
        conversation = null;
      }
      await _local.show(
        // Calls keep a per-room id (a late cancellation of an old room must not
        // erase a newer call), chats keep a stable per-chat id (read receipts
        // cancel it and new messages replace the previous text), everything
        // else keeps a per-event id.
        id: event.isCall
            ? (callRoom != null
                  ? callNotificationId(callRoom)
                  : kCallNotificationId)
            : chatId != null
            ? chatNotificationId(chatId)
            : notificationSystemId(event.id),
        title: title,
        body: body,
        notificationDetails: _buildNotificationDetails(
          title: title,
          body: body,
          isCall: event.isCall,
          isSecret: isSecret,
          chatId: chatId,
          strings: strings,
          sound: options.sound,
          conversation: conversation,
        ),
        payload: jsonEncode({...data, 'account_id': account}),
      );
    } catch (error) {
      debugPrint('[Push] LOCAL_NOTIFICATION_ERROR $error');
    }
  }

  static void registerBackgroundHandler() {
    if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  }

  static Future<void> init() async {
    registerBackgroundHandler();
    // Notification permission is requested by the authenticated shell/settings
    // UX, rather than blocking bootstrap or showing a prompt over the splash.
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('ic_notification');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );
    if (!kIsWeb) {
      await _local.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
    }

    if (!kIsWeb) {
      final NotificationAppLaunchDetails? launch = await _local
          .getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _pendingLocalResponse = launch?.notificationResponse;
      }
    }

    final strings = await _strings();
    final AndroidNotificationChannel messagesChannel =
        AndroidNotificationChannel(
          'niosmess_messages',
          strings.noticeMessagesChannel,
          description: strings.noticeMessagesChannel,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList(<int>[0, 200, 100, 200]),
        );
    final AndroidNotificationChannel callsChannel = AndroidNotificationChannel(
      'niosmess_calls',
      strings.noticeCallsChannel,
      description: strings.noticeCallsChannel,
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList(<int>[0, 400, 200, 400]),
    );
    final AndroidNotificationChannel updatesChannel =
        AndroidNotificationChannel(
          'niosmess_updates',
          strings.noticeUpdatesChannel,
          description: strings.noticeUpdatesChannel,
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
        );

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(messagesChannel);
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          'niosmess_messages_silent',
          strings.noticeSilentMessages,
          importance: Importance.high,
          playSound: false,
        ),
      );
      await androidPlugin.createNotificationChannel(callsChannel);
      await androidPlugin.createNotificationChannel(updatesChannel);
    }

    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      _onForegroundMessage,
    );
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _onNotificationTap2,
    );

    installNotificationBridge(
      handleNotificationData,
      (data) => _messages.add(data),
    );
    await configureAccount(_accountId, ready: _routingReady);
    final RemoteMessage? initial = await _fcm.getInitialMessage();
    if (initial != null) {
      pendingNotificationData = initial.data;
    }
  }

  static Map<String, dynamic>? pendingNotificationData;
  static NotificationResponse? _pendingLocalResponse;

  static void checkAndHandlePendingNotification() {
    if (!_routingReady) return;
    final response = _pendingLocalResponse;
    _pendingLocalResponse = null;
    if (response != null) _onNotificationTap(response);
    if (pendingNotificationData != null) {
      final Map<String, dynamic> data = pendingNotificationData!;
      pendingNotificationData = null;
      handleNotificationData(data);
    }
  }

  static Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedAppSubscription?.cancel();
    _foregroundSubscription = null;
    _openedAppSubscription = null;
  }

  static Future<String?> getToken() async {
    try {
      await _firebaseBootstrap?.future;
      if (!await isPermissionGranted()) return null;
      if (kIsWeb) {
        return await _fcm.getToken(vapidKey: kVapidKey);
      }
      return await _fcm.getToken();
    } catch (e) {
      debugPrint('[Push] TOKEN_UNAVAILABLE');
      return null;
    }
  }

  static Future<void> revokeToken() async {
    if (!supportsPush) return;
    try {
      await _fcm.deleteToken();
    } catch (_) {
      debugPrint('[Push] TOKEN_REVOCATION_PENDING');
    }
  }

  static Stream<String> get onTokenRefresh => _fcm.onTokenRefresh;

  static Future<void> _onForegroundMessage(RemoteMessage message) async {
    final data = <String, dynamic>{
      ...message.data,
      if (message.notification?.title != null)
        'title': message.notification!.title,
      if (message.notification?.body != null)
        'body': message.notification!.body,
    };
    final event = NotificationEvent.fromJson(data);
    if (_accountId == null ||
        (event.accountId == null && data['action'] != 'install_update') ||
        !event.belongsTo(_accountId!) ||
        event.expiredAt(DateTime.now())) {
      return;
    }
    if (event.isCall) {
      final prefs = await SharedPreferences.getInstance();
      final options =
          jsonDecode(
                prefs.getString('notification_preferences_$_accountId') ?? '{}',
              )
              as Map<String, dynamic>;
      if ((prefs.getBool('ui.notifications') ?? true) &&
          options['calls'] != false) {
        _incomingCalls.add(data);
      }
      return;
    }
    _messages.add(data);
  }

  static const int kCallNotificationId = 999999;

  /// Callback when user taps 'Принять' on a call notification
  static void Function(Map<String, dynamic> data)? onCallAccepted;

  /// Callback when user taps 'Отклонить' on a call notification
  static void Function(Map<String, dynamic> data)? onCallDeclined;

  /// Callback when user sends an inline reply right from the notification shade
  static Future<void> Function(int chatId, String text)? onInlineReply;

  /// Callback when user taps 'Mark as read' on a chat notification
  static Future<void> Function(int chatId)? onMarkRead;

  static Future<void> showIncomingCallNotification({
    required int chatId,
    required int callId,
    required String roomId,
    required String callerName,
    required bool isVideo,
  }) async {
    final Map<String, dynamic> data = <String, dynamic>{
      'type': 'incoming_call',
      'chat_id': chatId,
      'call_id': callId,
      'message_id': callId,
      'room_id': roomId,
      'caller_nickname': callerName,
      'is_video': isVideo,
    };
    if (kIsWeb) {
      return; // Foreground call UI is already visible; worker handles hidden tabs.
    }
    final strings = await _strings();
    final body = isVideo
        ? strings.noticeIncomingVideo
        : strings.noticeIncomingCall;
    final prefs = await SharedPreferences.getInstance();
    final options =
        jsonDecode(
              prefs.getString('notification_preferences_$_accountId') ?? '{}',
            )
            as Map<String, dynamic>;
    await prefs.setString('notifications.ringing_room', roomId);
    await _local.show(
      id: callNotificationId(roomId),
      title: callerName,
      body: body,
      notificationDetails: _buildNotificationDetails(
        title: callerName,
        body: body,
        isCall: true,
        chatId: chatId,
        strings: strings,
        sound: options['sound'] != false,
      ),
      payload: jsonEncode({
        ...data,
        'account_id': _accountId,
        'expires_at': DateTime.now()
            .toUtc()
            .add(const Duration(seconds: 60))
            .toIso8601String(),
      }),
    );
  }

  static Future<void> cancelCallNotification({String? roomId}) async {
    if (kIsWeb) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final current = prefs.getString('notifications.ringing_room');
      final endedRoom = roomId ?? current;
      if (endedRoom != null) {
        final ended = {
          ...?prefs.getStringList('notifications.ended_calls'),
          endedRoom,
        }.toList();
        await prefs.setStringList(
          'notifications.ended_calls',
          ended.skip(ended.length > 128 ? ended.length - 128 : 0).toList(),
        );
        // show() never posted tags, so the old `cancel(id: 0, tag: ...)` call
        // matched nothing and ended calls rang until they timed out.
        await _local.cancel(id: callNotificationId(endedRoom));
        await _local.cancel(id: kCallNotificationId);
      }
      // A late cancellation from an old room cannot erase a newer incoming call.
      if (roomId == null || current == roomId) {
        await _local.cancel(id: kCallNotificationId);
        await prefs.remove('notifications.ringing_room');
      }
    } catch (_) {}
  }

  static Future<void> cancelChatNotification(int chatId) async {
    // Notifications were posted without tags, so this cancel never matched
    // anything and read receipts left stale notifications on the phone.
    _conversationThreads.remove(chatId);
    if (!kIsWeb) {
      try {
        await _local.cancel(id: chatNotificationId(chatId));
      } catch (_) {}
    }
  }

  /// Clears the chat's notification because its screen just attached, instead
  /// of waiting for the read receipt to come back.
  ///
  /// A backgrounded app is excluded for the same reason read receipts are (see
  /// `ChatMessagesNotifier.markRead`): a route can be built while the user is
  /// not looking at it, and its notification has to survive until they do.
  /// Unlike [cancelChatNotification], no account check is needed — the plugin
  /// only holds notifications posted for `notifications.active_account`
  /// ([showLocalNotification] refuses everything else), and a chat id maps to
  /// the same notification id for any account.
  static Future<void> cancelChatNotificationOnOpen(int chatId) async {
    if (!isForeground) return;
    await cancelChatNotification(chatId);
  }

  static void _onNotificationTap(NotificationResponse response) {
    if (response.payload == null) return;
    try {
      final Map<String, dynamic> data =
          jsonDecode(response.payload!) as Map<String, dynamic>;

      if ((response.actionId?.isNotEmpty ?? false)) {
        data['notification_action'] = response.actionId;
      }
      if ((response.input?.trim().isNotEmpty ?? false)) {
        data['notification_input'] = response.input!.trim();
      }
      if (response.actionId == 'action_mark_read') {
        final chatId = int.tryParse(data['chat_id']?.toString() ?? '');
        if (chatId != null && chatId > 0) {
          unawaited(cancelChatNotification(chatId));
          final handler = onMarkRead;
          if (handler != null) {
            unawaited(handler(chatId));
            return;
          }
        }
      }
      if (response.actionId == 'action_reply') {
        final chatId = int.tryParse(data['chat_id']?.toString() ?? '');
        final replyText = response.input?.trim() ?? '';
        if (chatId != null && chatId > 0 && replyText.isNotEmpty) {
          unawaited(cancelChatNotification(chatId));
          final handler = onInlineReply;
          if (handler != null) {
            unawaited(handler(chatId, replyText));
            return;
          }
        }
      }
      handleNotificationData(data);
    } catch (_) {}
  }

  static void _onNotificationTap2(RemoteMessage message) {
    handleNotificationData(message.data);
  }

  static void handleNotificationData(Map<String, dynamic> data) {
    if (!_routingReady) {
      pendingNotificationData = Map.from(data);
      return;
    }
    final event = NotificationEvent.fromJson(data);
    if (_accountId == null ||
        (event.accountId == null && data['action'] != 'install_update') ||
        !event.belongsTo(_accountId!) ||
        event.expiredAt(DateTime.now())) {
      return;
    }
    final clickId = data['_click_id']?.toString();
    if (clickId != null) {
      if (!_handledClicks.add(clickId)) return;
      if (_handledClicks.length > 128) {
        _handledClicks.remove(_handledClicks.first);
      }
    }
    if (event.isCancellation) {
      unawaited(cancelCallNotification(roomId: data['room_id']?.toString()));
      return;
    }
    if (event.isCall) {
      unawaited(cancelCallNotification());
      switch (data['notification_action']) {
        case 'action_accept':
          onCallAccepted?.call(data);
        case 'action_decline':
          onCallDeclined?.call(data);
        default:
          _incomingCalls.add(Map<String, dynamic>.from(data));
      }
      return;
    }
    final String? action = data['action']?.toString();
    if (action == 'install_update') {
      final String? apkPath = data['apk_path']?.toString();
      if (apkPath != null && apkPath.isNotEmpty) {
        OpenFile.open(apkPath, type: 'application/vnd.android.package-archive');
      }
      return;
    }

    _messages.add(data);
    final target = event.target;
    if (target != null) AppRouter.navigatorKey.currentContext?.go(target);
  }
}
