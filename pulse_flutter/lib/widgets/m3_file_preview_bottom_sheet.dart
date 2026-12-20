import 'package:pulse_flutter/core/media/browser_playback_stub.dart'
    if (dart.library.js_interop) 'package:pulse_flutter/core/media/browser_playback_web.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:universal_io/io.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/core/utils/app_error_formatter.dart';
import 'package:pulse_flutter/core/utils/shared_utilities.dart';
import 'package:pulse_flutter/core/utils/file_opener.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';

class M3FilePreviewBottomSheet extends StatelessWidget {
  const M3FilePreviewBottomSheet({
    super.key,
    required this.fileName,
    required this.fileSize,
    this.fileBytes,
    this.filePath,
    this.mediaUrl,
    this.e2eeFileKey,
    this.onForward,
    this.hostContext,
    @visibleForTesting this.desktopSaveDir,
  });

  final Uint8List? fileBytes;
  final String fileName;
  final int fileSize;
  final String? filePath;
  final String? mediaUrl;
  final String? e2eeFileKey;
  final Future<void> Function()? onForward;
  final BuildContext? hostContext;
  @visibleForTesting
  final Future<Directory> Function()? desktopSaveDir;

  FileTypeInfo get typeInfo =>
      FileTypeDetector.detect(fileName: fileName, filePath: filePath);

  bool get hasBytes => fileBytes != null && fileBytes!.isNotEmpty;
  bool get hasLocalPath => (filePath ?? '').trim().isNotEmpty;
  bool get hasRemoteUrl => (mediaUrl ?? '').trim().isNotEmpty;
  bool get canPreviewNow {
    if (typeInfo.isImage) return hasRemoteUrl || hasBytes || hasLocalPath;
    if (typeInfo.isVideo) return hasRemoteUrl || hasLocalPath;
    if (typeInfo.isAudio) return hasRemoteUrl || hasLocalPath;
    if (typeInfo.isPdf) return hasRemoteUrl || hasBytes || hasLocalPath;
    final String ext =
        fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    if (ext == 'md' ||
        ext == 'docx' ||
        ext == 'doc' ||
        typeInfo.category == FileTypeCategory.text ||
        typeInfo.category == FileTypeCategory.code) {
      return hasRemoteUrl || hasBytes || hasLocalPath;
    }
    return false;
  }

  bool get canOpenNow => hasRemoteUrl || hasLocalPath;
  bool get canDownloadNow => hasRemoteUrl || hasBytes;
  bool get canCopyReference =>
      !(mediaUrl?.startsWith('nios-stream://') ?? false) && (hasRemoteUrl || hasLocalPath);

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.30,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InkWell(
                onTap: () => _showFullName(context),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: ShapeDecoration(
                    color: colorScheme.surfaceContainerLow,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                         getIconDataByName(typeInfo.icon),
                        color: Color(typeInfo.color),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _shortFileName(fileName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        FileTypeDetector.formatFileSize(fileSize),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  _PreviewActionButton(
                    icon: Icons.save_alt_rounded,
                    label: context.l10n.filePreviewSave,
                    onPressed: canDownloadNow ? () => _saveFile(context) : null,
                  ),
                  _PreviewActionButton(
                    icon: Icons.link_rounded,
                    label: context.l10n.filePreviewLink,
                    onPressed: canCopyReference
                        ? () => _copyReference(context)
                        : null,
                  ),
                  _PreviewActionButton(
                    icon: Icons.open_in_new_rounded,
                    label: context.l10n.filePreviewOpen,
                    onPressed: canPreviewNow || canOpenNow
                        ? () => _openPrimary(context)
                        : null,
                  ),
                  _PreviewActionButton(
                    icon: Icons.forward_to_inbox_rounded,
                    label: context.l10n.filePreviewForward,
                    onPressed: onForward == null
                        ? null
                        : () => _forwardFile(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _shortFileName(String name) {
    final String trimmed = name.trim();
    if (trimmed.length <= 24) return trimmed;
    final int dot = trimmed.lastIndexOf('.');
    final String ext = dot > 0 && trimmed.length - dot <= 8
        ? trimmed.substring(dot)
        : '';
    final String stem = ext.isEmpty ? trimmed : trimmed.substring(0, dot);
    if (stem.length <= 18) return trimmed;
    return '${stem.substring(0, 8)}...${stem.substring(stem.length - 6)}$ext';
  }

  Future<void> _showFullName(BuildContext context) async {
    await showAppDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AppDialog(
        title: context.l10n.filePreviewFileName,
        icon: Icons.description_rounded,
        actions: <AppDialogAction>[
          AppDialogAction(
            label: context.l10n.filePreviewClose,
            isPrimary: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
        child: SelectableText(fileName),
      ),
    );
  }

  Future<void> _openPrimary(BuildContext context) async {
    if (canPreviewNow) {
      await _previewFile(context);
      return;
    }
    await _openFile(context);
  }

  Future<void> _saveFile(BuildContext context) async {
    final BuildContext toastContext =
        (hostContext != null && hostContext!.mounted)
        ? hostContext!
        : (ScaffoldMessenger.maybeOf(context)?.context ?? context);
    final WebSocketClient wsClient = ProviderScope.containerOf(
      context,
    ).read(webSocketClientProvider);
    Navigator.of(context).pop();
    await saveM3File(
      context: toastContext,
      fileName: fileName,
      fileSize: fileSize,
      fileBytes: fileBytes,
      mediaUrl: hasRemoteUrl ? mediaUrl : null,
      e2eeFileKey: e2eeFileKey,
      wsClient: wsClient,
      desktopSaveDir: desktopSaveDir,
    );
  }

  Future<void> _forwardFile(BuildContext context) async {
    Navigator.of(context).pop();
    await onForward?.call();
  }

  Future<void> _previewFile(BuildContext context) async {
    Navigator.of(context).pop();

    final Object? routeExtra = hasBytes
        ? (e2eeFileKey != null && e2eeFileKey!.isNotEmpty
            ? <String, dynamic>{'bytes': fileBytes, 'e2eeFileKey': e2eeFileKey}
            : fileBytes)
        : e2eeFileKey;

    if (typeInfo.isImage) {
      await context.push(
        '/file-viewer?name=${Uri.encodeComponent(fileName)}'
        '${hasRemoteUrl ? '&url=${Uri.encodeComponent(mediaUrl!)}' : ''}'
        '${hasLocalPath ? '&path=${Uri.encodeComponent(filePath!)}' : ''}',
        extra: routeExtra,
      );
      return;
    }

    if (typeInfo.isVideo && (hasRemoteUrl || hasLocalPath)) {
      await context.push(
        '/file-viewer?name=${Uri.encodeComponent(fileName)}'
        '${hasRemoteUrl ? '&url=${Uri.encodeComponent(mediaUrl!)}' : ''}'
        '${hasLocalPath ? '&path=${Uri.encodeComponent(filePath!)}' : ''}',
        extra: routeExtra,
      );
      return;
    }

    if (typeInfo.isAudio && (hasRemoteUrl || hasLocalPath || hasBytes)) {
      await context.push(
        '/file-viewer?name=${Uri.encodeComponent(fileName)}'
        '${hasRemoteUrl ? '&url=${Uri.encodeComponent(mediaUrl!)}' : ''}'
        '${hasLocalPath ? '&path=${Uri.encodeComponent(filePath!)}' : ''}',
        extra: routeExtra,
      );
      return;
    }

    if (typeInfo.isPdf && (hasRemoteUrl || hasBytes || hasLocalPath)) {
      await context.push(
        '/file-viewer?name=${Uri.encodeComponent(fileName)}'
        '${hasRemoteUrl ? '&url=${Uri.encodeComponent(mediaUrl!)}' : ''}'
        '${hasLocalPath ? '&path=${Uri.encodeComponent(filePath!)}' : ''}',
        extra: routeExtra,
      );
      return;
    }

    final String ext =
        fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    if (ext == 'md' ||
        ext == 'docx' ||
        ext == 'doc' ||
        typeInfo.isDocument ||
        typeInfo.category == FileTypeCategory.text ||
        typeInfo.category == FileTypeCategory.code) {
      await context.push(
        '/file-viewer?name=${Uri.encodeComponent(fileName)}'
        '${hasRemoteUrl ? '&url=${Uri.encodeComponent(mediaUrl!)}' : ''}'
        '${hasLocalPath ? '&path=${Uri.encodeComponent(filePath!)}' : ''}',
        extra: routeExtra,
      );
      return;
    }
  }

  Future<void> _openFile(BuildContext context) async {
    if (mediaUrl?.startsWith('nios-stream://') ?? false) {
      await _saveFile(context);
      return;
    }
    Navigator.of(context).pop();
    if (hasRemoteUrl) {
      await FileOpener.openUrl(context, mediaUrl!);
      return;
    }
    if (hasLocalPath) {
      await FileOpener.openFile(
        context: context,
        filePath: filePath!,
        fileName: fileName,
      );
    }
  }

  Future<void> _copyReference(BuildContext context) async {
    Navigator.of(context).pop();
    final String reference = hasRemoteUrl ? mediaUrl! : (filePath ?? fileName);
    await Clipboard.setData(ClipboardData(text: reference));
    if (!context.mounted) return;
    AppToast.showInfo(
      context,
      hasRemoteUrl ? context.l10n.filePreviewLinkCopied : context.l10n.filePreviewPathCopied,
    );
  }
}

class _PreviewActionButton extends StatelessWidget {
  const _PreviewActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool enabled = onPressed != null;

    return SizedBox(
      width: 68,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton.filledTonal(onPressed: onPressed, icon: Icon(icon)),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: enabled
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface.withValues(alpha: 0.38),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

const int _maxSaveFileNameUtf8Bytes = 200;
final RegExp _windowsReservedDeviceName = RegExp(
  r'^(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$',
  caseSensitive: false,
);

String _truncateUtf8(String value, int maxBytes) {
  if (maxBytes <= 0 || value.isEmpty) return '';
  final StringBuffer buffer = StringBuffer();
  int usedBytes = 0;
  for (final int rune in value.runes) {
    final String char = String.fromCharCode(rune);
    final int charBytes = utf8.encode(char).length;
    if (usedBytes + charBytes > maxBytes) break;
    buffer.write(char);
    usedBytes += charBytes;
  }
  return buffer.toString();
}

@visibleForTesting
String sanitizeSaveFileName(String raw) {
  final String normalized = raw
      .replaceAll('\\', '/')
      .replaceFirst(RegExp(r'^[A-Za-z]:'), '');
  final String rawBase = p.posix.basename(normalized).trim();
  if (rawBase
      .replaceAll(RegExp(r'[\x00-\x1f\x7f\\/:*?"<>|.\s]+'), '')
      .isEmpty) {
    return 'download';
  }
  String cleaned = rawBase
      .replaceAll(RegExp(r'[\x00-\x1f\x7f\\/:*?"<>|]'), '_')
      .trim()
      .replaceAll(RegExp(r'[. ]+$'), '');
  if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
    return 'download';
  }
  final String firstSegment = cleaned.split('.').first;
  if (_windowsReservedDeviceName.hasMatch(firstSegment)) {
    cleaned = '_$cleaned';
  }
  if (utf8.encode(cleaned).length > _maxSaveFileNameUtf8Bytes) {
    final String stem = p.posix.basenameWithoutExtension(cleaned);
    final String ext = p.posix.extension(cleaned);
    if (ext.isNotEmpty && utf8.encode(ext).length <= 32) {
      final int stemBudget =
          _maxSaveFileNameUtf8Bytes - utf8.encode(ext).length;
      final String truncatedStem = _truncateUtf8(
        stem,
        stemBudget,
      ).replaceAll(RegExp(r'[. ]+$'), '');
      cleaned = truncatedStem.isEmpty
          ? _truncateUtf8(
              cleaned,
              _maxSaveFileNameUtf8Bytes,
            ).replaceAll(RegExp(r'[. ]+$'), '')
          : '$truncatedStem$ext';
    } else {
      cleaned = _truncateUtf8(
        cleaned,
        _maxSaveFileNameUtf8Bytes,
      ).replaceAll(RegExp(r'[. ]+$'), '');
    }
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'download';
    }
    if (_windowsReservedDeviceName.hasMatch(cleaned.split('.').first)) {
      cleaned = '_$cleaned';
    }
  }
  return cleaned;
}

Future<String> _saveFileToDesktop(
  String fileName, {
  String? sourceFilePath,
  Uint8List? bytes,
  Future<Directory> Function()? desktopSaveDir,
}) async {
  if (sourceFilePath == null && bytes == null) {
    throw StateError('No file source provided');
  }
  final Directory dir;
  if (desktopSaveDir != null) {
    dir = await desktopSaveDir();
  } else {
    Directory? downloads;
    try {
      downloads = await getDownloadsDirectory();
    } catch (_) {}
    dir = downloads ?? await getApplicationDocumentsDirectory();
  }
  await dir.create(recursive: true);
  final String safeName = sanitizeSaveFileName(fileName);
  final String stem = p.posix.basenameWithoutExtension(safeName);
  final String ext = p.posix.extension(safeName);
  File target = File(p.join(dir.path, safeName));
  int suffix = 1;
  while (await FileSystemEntity.type(target.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    target = File(p.join(dir.path, '$stem ($suffix)$ext'));
    suffix++;
  }
  if (sourceFilePath != null) {
    await File(sourceFilePath).copy(target.path);
  } else {
    await target.writeAsBytes(bytes!, flush: true);
  }
  return target.path;
}

Future<void> saveM3File({
  required BuildContext context,
  required String fileName,
  required int fileSize,
  Uint8List? fileBytes,
  String? mediaUrl,
  String? e2eeFileKey,
  WebSocketClient? wsClient,
  @visibleForTesting Future<Directory> Function()? desktopSaveDir,
}) async {
  final bool hasBytes = fileBytes != null && fileBytes.isNotEmpty;
  final bool hasRemoteUrl = (mediaUrl ?? '').trim().isNotEmpty;
  final String safeName = sanitizeSaveFileName(fileName);

  try {
    if (!kIsWeb && hasRemoteUrl && mediaUrl!.startsWith('nios-stream://')) {
      if (e2eeFileKey == null) throw StateError('Secret file key missing');
      bool saved = false;
      await WsMediaFetcher.withSecretStreamExport(
        filePath: mediaUrl,
        e2eeFileKey: base64Decode(e2eeFileKey),
        consume: (path) async {
          if (Platform.isAndroid || Platform.isIOS) {
            final String? savedPath = await FlutterFileDialog.saveFile(
              params: SaveFileDialogParams(
                sourceFilePath: path,
                fileName: safeName,
              ),
            );
            saved = savedPath != null;
          } else {
            await _saveFileToDesktop(
              safeName,
              sourceFilePath: path,
              desktopSaveDir: desktopSaveDir,
            );
            saved = true;
          }
        },
      );
      if (saved && context.mounted) {
        AppToast.showSuccess(context, context.l10n.filePreviewSaved);
      }
      return;
    }
    final Uint8List data;
    if (hasBytes) {
      data = fileBytes;
    } else if (hasRemoteUrl) {
      if (wsClient == null) {
        throw Exception('No download client available');
      }
      Uint8List? fileKey;
      if (e2eeFileKey != null && e2eeFileKey.isNotEmpty) {
        fileKey = base64Decode(e2eeFileKey);
      } else {
        fileKey = null;
      }
      data = await WsMediaFetcher.fetchAndDecryptMedia(
        filePath: mediaUrl!,
        wsClient: wsClient,
        e2eeFileKey: fileKey,
      );
    } else {
      throw Exception('Nothing to save');
    }

    bool saved = false;
    if (kIsWeb) {
      downloadBrowserBytes(data, safeName);
      saved = true;
    } else if (Platform.isAndroid || Platform.isIOS) {
      final String? savedPath = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(data: data, fileName: safeName),
      );
      saved = savedPath != null;
    } else {
      await _saveFileToDesktop(
        safeName,
        bytes: data,
        desktopSaveDir: desktopSaveDir,
      );
      saved = true;
    }
    if (!saved || !context.mounted) return;
    AppToast.showSuccess(
      context,
      kIsWeb ? context.l10n.webDownloadStarted : context.l10n.filePreviewSaved,
    );
  } catch (error) {
    if (!context.mounted) return;
    final Object formatted = error is FileSystemException
        ? context.l10n.filePreviewSaveError(error.message)
        : AppErrorFormatter.format(error, l10n: context.l10n);
    AppToast.showError(context, formatted);
  }
}

Future<void> showM3FilePreview({
  required BuildContext context,
  required String fileName,
  required int fileSize,
  Uint8List? fileBytes,
  String? filePath,
  String? mediaUrl,
  String? e2eeFileKey,
  Future<void> Function()? onForward,
  @visibleForTesting Future<Directory> Function()? desktopSaveDir,
}) async {
  await AppModal.showSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) => M3FilePreviewBottomSheet(
      fileName: fileName,
      fileSize: fileSize,
      fileBytes: fileBytes,
      filePath: filePath,
      mediaUrl: mediaUrl,
      e2eeFileKey: e2eeFileKey,
      onForward: onForward,
      hostContext: context,
      desktopSaveDir: desktopSaveDir,
    ),
  );
}
