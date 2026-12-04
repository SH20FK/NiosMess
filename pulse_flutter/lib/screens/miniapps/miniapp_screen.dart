import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/services/miniapps/miniapp_desktop_host_stub.dart'
    if (dart.library.io) 'package:pulse_flutter/services/miniapps/miniapp_desktop_host_io.dart';
import 'package:pulse_flutter/services/miniapps/miniapp_e2ee_client.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win_wv;

/// Strict Content-Security-Policy blocking all network, frames, plugins, and external scripts.
const String _kMiniAppSandboxCsp =
    "default-src 'none'; "
    "script-src 'unsafe-inline'; "
    "style-src 'unsafe-inline'; "
    "img-src data: blob:; "
    "font-src data:; "
    "connect-src 'none'; "
    "frame-src 'none'; "
    "object-src 'none'; "
    "base-uri 'none'; "
    "form-action 'none';";

String _hexColor(Color c) {
  final argb = c.toARGB32() & 0xFFFFFF;
  return '#${argb.toRadixString(16).padLeft(6, '0')}';
}

String wrapSandboxedMiniAppHtml(
  String rawHtml,
  MiniAppUserInfo user,
  ColorScheme scheme,
) {
  final userJson = jsonEncode(<String, dynamic>{
    'id': user.id,
    'username': user.username,
    'display_name': user.displayName,
    'avatar_url': user.avatarUrl,
    'bio': user.bio,
    'is_plus': user.isPlus,
  });
  final themeJson = jsonEncode(<String, dynamic>{
    'dark': scheme.brightness == Brightness.dark,
    'primary': _hexColor(scheme.primary),
    'surface': _hexColor(scheme.surface),
    'onSurface': _hexColor(scheme.onSurface),
  });
  final bridgeScript = '''
<meta http-equiv="Content-Security-Policy" content="$_kMiniAppSandboxCsp">
<script>
(function() {
  const _listeners = [];
  function _postControl(cmd, payload) {
    try {
      if (window.NiosControl && typeof window.NiosControl.postMessage === 'function') {
        window.NiosControl.postMessage(JSON.stringify(Object.assign({cmd: cmd}, payload || {})));
      }
    } catch (_) {}
  }
  window.__niosDispatch = function(payload) {
    for (const fn of _listeners) {
      try { fn(payload); } catch (_) {}
    }
  };
  window.NiosApp = Object.freeze({
    user: Object.freeze($userJson),
    theme: Object.freeze($themeJson),
    send: function(data) {
      try {
        if (window.NiosBridge && typeof window.NiosBridge.postMessage === 'function') {
          window.NiosBridge.postMessage(JSON.stringify(data));
        }
      } catch (_) {}
    },
    onMessage: function(cb) {
      if (typeof cb === 'function') _listeners.push(cb);
    },
    haptic: function(type) { _postControl('haptic', {type: type || 'tap'}); },
    showToast: function(text, type) { _postControl('toast', {text: String(text || ''), type: type || 'info'}); },
    setTitle: function(title) { _postControl('set_title', {title: String(title || '')}); },
    close: function() { _postControl('close'); }
  });
})();
</script>
''';

  final lower = rawHtml.toLowerCase();
  final headIdx = lower.indexOf('<head>');
  if (headIdx != -1) {
    final insertAt = headIdx + '<head>'.length;
    return rawHtml.substring(0, insertAt) + bridgeScript + rawHtml.substring(insertAt);
  }
  return '<!doctype html><html><head>$bridgeScript</head><body>$rawHtml</body></html>';
}

class MiniAppScreen extends ConsumerStatefulWidget {
  const MiniAppScreen({
    required this.botUsername,
    super.key,
  });

  final String botUsername;

  @override
  ConsumerState<MiniAppScreen> createState() => _MiniAppScreenState();
}

class _MiniAppScreenState extends ConsumerState<MiniAppScreen> {
  MiniAppE2eeClient? _client;
  StreamSubscription<MiniAppTunnelEvent>? _sub;
  WebViewController? _webController;
  win_wv.WebviewController? _winController;
  StreamSubscription<dynamic>? _winMsgSub;
  DesktopMiniAppHost? _desktopHost;
  Uri? _desktopUri;

  String _title = '';
  String? _errorCode;
  String? _errorMessage;
  bool _loading = true;
  bool _isEmbeddedWebViewSupported = false;
  bool _isWindows = false;

  @override
  void initState() {
    super.initState();
    _title = '@${widget.botUsername.replaceFirst(RegExp(r'^@+'), '')}';
    _isWindows = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    _isEmbeddedWebViewSupported = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    _startTunnel();
  }

  void _startTunnel() {
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty) {
      setState(() {
        _loading = false;
        _errorCode = 'unauthorized';
        _errorMessage = 'Требуется авторизация';
      });
      return;
    }

    final client = MiniAppE2eeClient(
      botUsername: widget.botUsername,
      wsClient: ref.read(webSocketClientProvider),
    );
    _client = client;
    _sub = client.events.listen(_onTunnelEvent);
    unawaited(client.connect());
  }

  void _handleBridgeMessage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      unawaited(_client?.sendEvent(decoded));
    } catch (_) {}
  }

  void _handleControlMessage(String raw) {
    if (!mounted) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      switch (decoded['cmd']) {
        case 'haptic':
          final t = decoded['type']?.toString();
          if (t == 'confirm') {
            HapticService.confirm();
          } else {
            HapticService.tap();
          }
        case 'toast':
          final text = decoded['text']?.toString() ?? '';
          if (text.isEmpty) return;
          final t = decoded['type']?.toString();
          if (t == 'success') {
            AppToast.showSuccess(context, text);
          } else if (t == 'error') {
            AppToast.showError(context, text);
          } else {
            AppToast.showInfo(context, text);
          }
        case 'set_title':
          final nextTitle = decoded['title']?.toString().trim() ?? '';
          if (nextTitle.isNotEmpty) {
            setState(() => _title = nextTitle);
          }
        case 'close':
          if (context.canPop()) context.pop();
      }
    } catch (_) {}
  }

  void _onTunnelEvent(MiniAppTunnelEvent event) {
    if (!mounted) return;
    if (event is MiniAppErrorEvent) {
      setState(() {
        _loading = false;
        _errorCode = event.code;
        _errorMessage = event.message;
      });
      return;
    }
    if (event is MiniAppBundleEvent) {
      final scheme = Theme.of(context).colorScheme;
      final sandboxedHtml = wrapSandboxedMiniAppHtml(event.html, event.user, scheme);
      if (_isWindows) {
        unawaited(_openWindowsWebView(sandboxedHtml, event.title));
        return;
      }
      if (!_isEmbeddedWebViewSupported) {
        if (kIsWeb) {
          setState(() {
            _loading = false;
            _title = event.title;
            _errorCode = 'web_unsupported';
            _errorMessage = 'Песочница мини-аппов доступна в приложении (Android, iOS, Windows, macOS, Linux).';
          });
          return;
        }
        final host = DesktopMiniAppHost(
          onBridgeMessage: _handleBridgeMessage,
          onControlMessage: _handleControlMessage,
        );
        unawaited(_desktopHost?.dispose());
        _desktopHost = host;
        unawaited(() async {
          final uri = await host.start(sandboxedHtml);
          if (!mounted) return;
          if (uri != null) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
          if (!mounted) return;
          setState(() {
            _title = event.title;
            _desktopUri = uri;
            _loading = false;
            _errorCode = null;
            _errorMessage = null;
          });
        }());
        return;
      }
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF101318))
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (NavigationRequest req) {
              final url = req.url.trim();
              final lower = url.toLowerCase();
              if (lower == 'about:blank' || lower.startsWith('data:text/html')) {
                return NavigationDecision.navigate;
              }
              if (lower.startsWith('http://') || lower.startsWith('https://')) {
                unawaited(_openProxiedLink(url));
              }
              return NavigationDecision.prevent;
            },
          ),
        )
        ..addJavaScriptChannel(
          'NiosBridge',
          onMessageReceived: (JavaScriptMessage msg) => _handleBridgeMessage(msg.message),
        )
        ..addJavaScriptChannel(
          'NiosControl',
          onMessageReceived: (JavaScriptMessage msg) => _handleControlMessage(msg.message),
        );
      unawaited(controller.loadHtmlString(sandboxedHtml));
      setState(() {
        _title = event.title;
        _webController = controller;
        _loading = false;
        _errorCode = null;
        _errorMessage = null;
      });
      return;
    }
    if (event is MiniAppMessageEvent) {
      final encoded = jsonEncode(event.data);
      _desktopHost?.dispatchToApp(encoded);
      unawaited(
        _winController?.executeScript('window.__niosDispatch($encoded);').catchError((_) {}),
      );
      unawaited(
        _webController?.runJavaScript('window.__niosDispatch($encoded);').catchError((_) {}),
      );
    }
  }

  Future<void> _openWindowsWebView(String sandboxedHtml, String title) async {
    try {
      await _winMsgSub?.cancel();
      await _winController?.dispose();
      final ctrl = win_wv.WebviewController();
      await ctrl.initialize();
      await ctrl.setBackgroundColor(const Color(0xFF101318));
      _winMsgSub = ctrl.webMessage.listen((dynamic raw) {
        try {
          final dynamic msg = raw is String ? jsonDecode(raw) : raw;
          if (msg is! Map) return;
          final data = msg['data']?.toString() ?? '';
          if (msg['channel'] == 'bridge') {
            _handleBridgeMessage(data);
          } else if (msg['channel'] == 'control') {
            _handleControlMessage(data);
          }
        } catch (_) {}
      });
      const winShim = '''
<script>
(function() {
  function _post(ch, s) {
    try {
      if (window.chrome && window.chrome.webview) {
        window.chrome.webview.postMessage({channel: ch, data: String(s || '')});
      }
    } catch (_) {}
  }
  window.NiosBridge = { postMessage: function(s) { _post('bridge', s); } };
  window.NiosControl = { postMessage: function(s) { _post('control', s); } };
})();
</script>
''';
      final lower = sandboxedHtml.toLowerCase();
      final headIdx = lower.indexOf('<head>');
      final winHtml = headIdx != -1
          ? sandboxedHtml.substring(0, headIdx + 6) +
              winShim +
              sandboxedHtml.substring(headIdx + 6)
          : '$winShim$sandboxedHtml';
      await ctrl.loadStringContent(winHtml);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _title = title;
        _winController = ctrl;
        _loading = false;
        _errorCode = null;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorCode = 'webview2_error';
        _errorMessage = 'Не удалось запустить WebView2: $e';
      });
    }
  }

  Future<void> _openProxiedLink(String targetUrl) async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Открыть ссылку через сервер?'),
        content: Text(
          'Чтобы не раскрывать ваш IP, страница откроется через прокси NiosMess:\n\n$targetUrl',
          style: const TextStyle(fontSize: 13),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Открыть'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty) return;
    try {
      final proxyUri = Uri.parse('${ApiConstants.devProxyOrigin}/api/miniapps/proxy')
          .replace(queryParameters: <String, String>{'url': targetUrl});
      final resp = await http.get(
        proxyUri,
        headers: <String, String>{'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (resp.statusCode >= 400) {
        AppToast.showError(context, 'Не удалось открыть ссылку (${resp.statusCode})');
        return;
      }
      await _webController?.loadHtmlString(resp.body);
    } catch (e) {
      if (mounted) AppToast.showError(context, e);
    }
  }

  Future<void> _openReportDialog() async {
    String selectedReason = 'Вредоносный или подозрительный контент';
    final detailsCtrl = TextEditingController();
    final reasons = <String>[
      'Вредоносный или подозрительный контент',
      'Фишинг / обман пользователей',
      'Спам или запрещённый контент',
      'Не работает / сломан',
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Пожаловаться на мини-апп'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final r in reasons)
                      RadioListTile<String>(
                        value: r,
                        groupValue: selectedReason,
                        title: Text(r, style: const TextStyle(fontSize: 14)),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedReason = v);
                        },
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: detailsCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Подробности (необязательно)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Отправить'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;
    try {
      await MiniAppE2eeClient.reportMiniApp(
        botUsername: widget.botUsername,
        wsClient: ref.read(webSocketClientProvider),
        reason: selectedReason,
        details: detailsCtrl.text.trim(),
      );
      if (mounted) {
        AppToast.showSuccess(context, 'Жалоба отправлена');
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, e);
      }
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    unawaited(_winMsgSub?.cancel());
    unawaited(_winController?.dispose());
    unawaited(_client?.dispose());
    unawaited(_desktopHost?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool isDesktopWindow = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);
    final botTag = '@${widget.botUsername.replaceFirst(RegExp(r'^@+'), '')}';
    final scaffold = Scaffold(
      appBar: AppBar(
        leading: isDesktopWindow
            ? IconButton(
                tooltip: 'Назад',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  if (context.canPop()) context.pop();
                },
              )
            : null,
        title: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.lock_rounded, size: 13, color: scheme.onPrimaryContainer),
                  const SizedBox(width: 4),
                  Text(
                    'E2EE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Пожаловаться',
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: _openReportDialog,
          ),
          if (isDesktopWindow)
            IconButton(
              tooltip: 'Закрыть',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                if (context.canPop()) context.pop();
              },
            ),
        ],
      ),
      body: _buildBody(scheme),
      bottomNavigationBar: isDesktopWindow
          ? Container(
              height: 28,
              alignment: Alignment.center,
              color: scheme.surfaceContainerLow,
              child: Text(
                botTag,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            )
          : null,
    );
    if (!isDesktopWindow) return scaffold;
    return Material(
      color: scheme.scrim.withValues(alpha: 0.54),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 680),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: scaffold,
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme scheme) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppLoadingIndicator(),
            SizedBox(height: 12),
            Text('E2EE-подключение к мини-аппу...'),
          ],
        ),
      );
    }
    if (_errorMessage != null) {
      final isPlus = _errorCode == 'plus_required';
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isPlus ? Icons.workspace_premium_rounded : Icons.shield_outlined,
                size: 56,
                color: isPlus ? scheme.primary : scheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              if (isPlus)
                FilledButton.icon(
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(Icons.star_rounded),
                  label: const Text('Оформить NiosPlus'),
                )
              else
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                      _errorMessage = null;
                      _errorCode = null;
                    });
                    unawaited(_sub?.cancel());
                    unawaited(_client?.dispose());
                    _startTunnel();
                  },
                  child: const Text('Повторить'),
                ),
            ],
          ),
        ),
      );
    }
    final winCtrl = _winController;
    if (winCtrl != null) {
      return win_wv.Webview(winCtrl);
    }
    final desktopUri = _desktopUri;
    if (desktopUri != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.open_in_browser_rounded, size: 56, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'Мини-апп «$_title» открыт в браузере через локальный E2EE-мост.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => launchUrl(desktopUri, mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Открыть снова'),
              ),
            ],
          ),
        ),
      );
    }
    final ctrl = _webController;
    if (ctrl == null) {
      return const SizedBox.shrink();
    }
    return WebViewWidget(controller: ctrl);
  }
}
