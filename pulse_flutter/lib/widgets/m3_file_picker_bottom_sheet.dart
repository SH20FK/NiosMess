import 'dart:async';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/chat/interactive_composer.dart';
import 'package:pulse_flutter/widgets/chat/live_location_card.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/widgets/media_grid_picker.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/quick_camera_capture_screen.dart';
import 'package:universal_io/io.dart';

String _resolvePickedAssetFilename(AssetEntity asset, File? file) {
  String? raw = asset.title?.trim();
  if (raw == null || raw.isEmpty) {
    raw = file?.path.split(RegExp(r'[/\\]')).last.trim();
  }
  if (asset.type == AssetType.video) {
    if (raw == null || raw.isEmpty || !raw.contains('.')) {
      return 'video_${asset.id}.mp4';
    }
    if (raw.toLowerCase().endsWith('.temp')) {
      return '${raw.substring(0, raw.length - 5)}.mp4';
    }
    return raw;
  }
  return (raw != null && raw.isNotEmpty) ? raw : 'photo_${asset.id}.jpg';
}

/// Result item from the M3 Attachment / File picker.
class M3FilePickerResult {
  M3FilePickerResult({
    required this.fileName,
    required this.fileSize,
    required this.mediaSubtype,
    this.filePath,
    this.fileBytes,
    this.caption,
    this.sendAsDocument = false,
  });

  final String fileName;
  final int fileSize;
  final String mediaSubtype;
  final String? filePath;
  final Uint8List? fileBytes;
  final String? caption;
  final bool sendAsDocument;

  FileTypeInfo get typeInfo => FileTypeDetector.detect(fileName: fileName);
  String get formattedSize => FileTypeDetector.formatFileSize(fileSize);
}

/// Opens the Telegram-style attachment bottom sheet with recent media grid,
/// quick camera capture tile, full gallery album access, document/audio pickers, and polls.
Future<List<M3FilePickerResult>?> showM3FilePicker(
  BuildContext context, {
  int? chatId,
  Future<void> Function(String content)? onSubmitInteractive,
  Future<void> Function(Duration duration)? onShareLiveLocation,
  bool showScheduledMessages = false,
  ValueChanged<String>? onOpenInteractive,
  VoidCallback? onShareLocation,
  VoidCallback? onScheduledMessages,
}) async {
  if (kIsWeb) {
    try {
      // Browser selection supplies bytes; no filesystem path or gallery plugin.
      final files = await FilePicker.pickFiles();
      final result = <M3FilePickerResult>[];
      for (final file in files) {
        final bytes = await file.readAsBytes();
        final type = FileTypeDetector.detect(fileName: file.name);
        result.add(
          M3FilePickerResult(
            fileName: file.name,
            fileSize: bytes.length,
            fileBytes: bytes,
            mediaSubtype: type.isImage
                ? 'photo'
                : type.isVideo
                ? 'video'
                : 'document',
            sendAsDocument: !type.isImage && !type.isVideo,
          ),
        );
      }
      return result.isEmpty ? null : result;
    } catch (error) {
      if (context.mounted) AppToast.showError(context, error);
      return null;
    }
  }
  return AppModal.showSheet<List<M3FilePickerResult>>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext ctx) => M3AttachmentBottomSheet(
      chatId: chatId,
      onSubmitInteractive: onSubmitInteractive,
      onShareLiveLocation: onShareLiveLocation,
      showScheduledMessages: showScheduledMessages,
      onOpenInteractive: onOpenInteractive,
      onShareLocation: onShareLocation,
      onScheduledMessages: onScheduledMessages,
    ),
  );
}

enum _AttachmentSheetPage { home, albums, interactive, location, scheduled }

class M3AttachmentBottomSheet extends StatefulWidget {
  const M3AttachmentBottomSheet({
    this.chatId,
    this.onSubmitInteractive,
    this.onShareLiveLocation,
    this.showScheduledMessages = false,
    this.onOpenInteractive,
    this.onShareLocation,
    this.onScheduledMessages,
    super.key,
  });

  final int? chatId;
  final Future<void> Function(String content)? onSubmitInteractive;
  final Future<void> Function(Duration duration)? onShareLiveLocation;
  final bool showScheduledMessages;
  final ValueChanged<String>? onOpenInteractive;
  final VoidCallback? onShareLocation;
  final VoidCallback? onScheduledMessages;

  @override
  State<M3AttachmentBottomSheet> createState() =>
      _M3AttachmentBottomSheetState();
}

class _M3AttachmentBottomSheetState extends State<M3AttachmentBottomSheet>
    with WidgetsBindingObserver {
  _AttachmentSheetPage _page = _AttachmentSheetPage.home;
  final List<AssetEntity> _recentAssets = <AssetEntity>[];
  final List<AssetEntity> _selectedAssets = <AssetEntity>[];
  final TextEditingController _captionController = CustomEmojiTextController();

  bool _isLoading = true;
  bool _hasPermission = true;
  bool _sendAsDocument = false;
  bool _isSending = false;
  bool _isLimited = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) {
      _loadRecentMedia();
    } else {
      _isLoading = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !kIsWeb) {
      if (!_hasPermission || _recentAssets.isEmpty) {
        _loadRecentMedia();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _openAppSettings() async {
    try {
      final bool opened = await openAppSettings();
      if (!opened) {
        await PhotoManager.openSetting();
      }
    } catch (_) {
      await PhotoManager.openSetting();
    }
  }

  Future<void> _manageLimitedSelection() async {
    HapticService.tap();
    try {
      await PhotoManager.presentLimited();
      if (mounted) {
        await _loadRecentMedia();
      }
    } catch (_) {}
  }

  Future<void> _loadRecentMedia() async {
    final bool isSupported =
        !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);
    if (!isSupported) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasPermission = true;
        });
      }
      return;
    }

    try {
      PermissionState perm = PermissionState.denied;
      try {
        perm =
            await PhotoManager.requestPermissionExtend(
              requestOption: const PermissionRequestOption(
                androidPermission: AndroidPermission(
                  type: RequestType.common,
                  mediaLocation: false,
                ),
              ),
            ).timeout(
              const Duration(seconds: 15),
              onTimeout: () => PermissionState.denied,
            );
      } catch (_) {}

      // Fallback: If common request failed or was denied, try image-only
      if (!perm.hasAccess && !perm.isAuth) {
        try {
          perm =
              await PhotoManager.requestPermissionExtend(
                requestOption: const PermissionRequestOption(
                  androidPermission: AndroidPermission(
                    type: RequestType.image,
                    mediaLocation: false,
                  ),
                ),
              ).timeout(
                const Duration(seconds: 10),
                onTimeout: () => PermissionState.denied,
              );
        } catch (_) {}
      }

      bool hasAccess = perm.hasAccess || perm.isAuth;

      // Fallback: Verify via permission_handler if permissions were granted in system settings
      if (!hasAccess && (Platform.isAndroid || Platform.isIOS)) {
        try {
          final bool photosOk =
              await Permission.photos.isGranted ||
              await Permission.photos.isLimited;
          final bool videosOk =
              await Permission.videos.isGranted ||
              await Permission.videos.isLimited;
          final bool storageOk = await Permission.storage.isGranted;
          if (photosOk || videosOk || storageOk) {
            hasAccess = true;
            await PhotoManager.setIgnorePermissionCheck(true);
          }
        } catch (_) {}
      }

      if (!hasAccess) {
        if (mounted) {
          setState(() {
            _hasPermission = false;
            _isLoading = false;
            _isLimited = false;
          });
        }
        return;
      }

      _isLimited = perm == PermissionState.limited;

      try {
        await PhotoManager.clearFileCache();
      } catch (_) {}

      List<AssetPathEntity> albums = <AssetPathEntity>[];

      // Stage 1: RequestType.common with creation date sorting filter
      try {
        albums =
            await PhotoManager.getAssetPathList(
              type: RequestType.common,
              hasAll: true,
              filterOption: FilterOptionGroup(
                orders: const <OrderOption>[
                  OrderOption(type: OrderOptionType.createDate, asc: false),
                ],
              ),
            ).timeout(
              const Duration(seconds: 12),
              onTimeout: () => <AssetPathEntity>[],
            );
      } catch (_) {}

      // Stage 2: RequestType.common without filter (in case MediaStore order option failed)
      if (albums.isEmpty) {
        try {
          albums =
              await PhotoManager.getAssetPathList(
                type: RequestType.common,
                hasAll: true,
              ).timeout(
                const Duration(seconds: 10),
                onTimeout: () => <AssetPathEntity>[],
              );
        } catch (_) {}
      }

      // Stage 3: RequestType.image with filter
      if (albums.isEmpty) {
        try {
          albums =
              await PhotoManager.getAssetPathList(
                type: RequestType.image,
                hasAll: true,
                filterOption: FilterOptionGroup(
                  orders: const <OrderOption>[
                    OrderOption(type: OrderOptionType.createDate, asc: false),
                  ],
                ),
              ).timeout(
                const Duration(seconds: 10),
                onTimeout: () => <AssetPathEntity>[],
              );
        } catch (_) {}
      }

      // Stage 4: RequestType.image without filter
      if (albums.isEmpty) {
        try {
          albums =
              await PhotoManager.getAssetPathList(
                type: RequestType.image,
                hasAll: true,
              ).timeout(
                const Duration(seconds: 10),
                onTimeout: () => <AssetPathEntity>[],
              );
        } catch (_) {}
      }

      // Stage 5: onlyAll common (fast single-query for main album)
      if (albums.isEmpty) {
        try {
          albums =
              await PhotoManager.getAssetPathList(
                type: RequestType.common,
                onlyAll: true,
              ).timeout(
                const Duration(seconds: 8),
                onTimeout: () => <AssetPathEntity>[],
              );
        } catch (_) {}
      }

      // Stage 6: onlyAll image
      if (albums.isEmpty) {
        try {
          albums =
              await PhotoManager.getAssetPathList(
                type: RequestType.image,
                onlyAll: true,
              ).timeout(
                const Duration(seconds: 8),
                onTimeout: () => <AssetPathEntity>[],
              );
        } catch (_) {}
      }

      if (albums.isNotEmpty) {
        AssetPathEntity primaryAlbum = albums.firstWhere(
          (AssetPathEntity a) => a.isAll,
          orElse: () => albums.first,
        );

        List<AssetEntity> assets = await primaryAlbum
            .getAssetListRange(start: 0, end: 45)
            .timeout(
              const Duration(seconds: 15),
              onTimeout: () => <AssetEntity>[],
            );

        // Fallback: If primary album returned 0 assets, look for a non-empty alternative album
        if (assets.isEmpty && albums.length > 1) {
          for (final AssetPathEntity alt in albums) {
            if (alt.id == primaryAlbum.id) continue;
            try {
              final List<AssetEntity> altAssets = await alt
                  .getAssetListRange(start: 0, end: 45)
                  .timeout(
                    const Duration(seconds: 8),
                    onTimeout: () => <AssetEntity>[],
                  );
              if (altAssets.isNotEmpty) {
                primaryAlbum = alt;
                assets = altAssets;
                break;
              }
            } catch (_) {}
          }
        }

        // Sort newest first by creation or modification date
        assets.sort((AssetEntity a, AssetEntity b) {
          final DateTime da = a.createDateTime.millisecondsSinceEpoch > 0
              ? a.createDateTime
              : a.modifiedDateTime;
          final DateTime db = b.createDateTime.millisecondsSinceEpoch > 0
              ? b.createDateTime
              : b.modifiedDateTime;
          return db.compareTo(da);
        });

        if (mounted) {
          setState(() {
            _recentAssets.clear();
            _recentAssets.addAll(assets);
            _hasPermission = true;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _recentAssets.clear();
            _hasPermission = true;
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasPermission = true;
          _isLoading = false;
        });
      }
    }
  }

  void _toggleAssetSelection(AssetEntity asset) {
    HapticService.tap();
    setState(() {
      if (_selectedAssets.any((a) => a.id == asset.id)) {
        _selectedAssets.removeWhere((a) => a.id == asset.id);
      } else {
        _selectedAssets.add(asset);
      }
    });
  }

  Future<void> _openCamera() async {
    HapticService.tap();
    final String? photoPath = await QuickCameraCaptureScreen.capturePhoto(
      context,
    );
    if (photoPath == null || !mounted) return;

    final File file = File(photoPath);
    final int fileSize = await file.length();
    final String fileName = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : 'camera_photo_${DateTime.now().millisecondsSinceEpoch}.jpg';

    final M3FilePickerResult result = M3FilePickerResult(
      filePath: photoPath,
      fileName: fileName,
      fileSize: fileSize,
      mediaSubtype: _sendAsDocument ? 'document' : 'photo',
      caption: _captionController.text.trim(),
      sendAsDocument: _sendAsDocument,
    );

    if (!mounted) return;
    Navigator.of(context).pop(<M3FilePickerResult>[result]);
  }

  void _goHome() {
    HapticService.tap();
    setState(() => _page = _AttachmentSheetPage.home);
  }

  void _openInteractive(String kind) {
    HapticService.tap();
    if (widget.onSubmitInteractive != null) {
      setState(() => _page = _AttachmentSheetPage.interactive);
      return;
    }
    Navigator.of(context).pop();
    widget.onOpenInteractive?.call(kind);
  }

  void _openShareLocation() {
    HapticService.tap();
    if (widget.onShareLiveLocation != null) {
      setState(() => _page = _AttachmentSheetPage.location);
      return;
    }
    Navigator.of(context).pop();
    widget.onShareLocation?.call();
  }

  void _openScheduledMessages() {
    HapticService.tap();
    if (widget.showScheduledMessages) {
      setState(() => _page = _AttachmentSheetPage.scheduled);
      return;
    }
    Navigator.of(context).pop();
    widget.onScheduledMessages?.call();
  }

  void _handleAlbumResults(List<MediaGridPickerResult> results) {
    if (!mounted) return;
    final List<M3FilePickerResult> converted = results
        .where((MediaGridPickerResult r) => r.filePath.isNotEmpty)
        .map(
          (MediaGridPickerResult r) => M3FilePickerResult(
            filePath: r.filePath,
            fileName: r.fileName,
            fileSize: r.fileSize,
            mediaSubtype: r.sendAsDocument ? 'document' : 'media',
            caption: r.caption,
            sendAsDocument: r.sendAsDocument,
          ),
        )
        .toList();
    if (converted.isNotEmpty) {
      Navigator.of(context).pop(converted);
    }
  }

  Future<void> _openFullGallery() async {
    HapticService.tap();
    final bool isSupported =
        !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);
    if (!isSupported) {
      await _pickFile(type: FileType.media, mediaSubtype: 'media');
      return;
    }
    setState(() => _page = _AttachmentSheetPage.albums);
  }

  Future<void> _pickFile({
    required FileType type,
    List<String>? allowedExtensions,
    required String mediaSubtype,
  }) async {
    HapticService.tap();
    final List<PlatformFile> result = await FilePicker.pickFiles(
      type: type,
      allowedExtensions: allowedExtensions,
    );

    if (result.isEmpty || !mounted) return;

    final List<M3FilePickerResult> pickerResults = <M3FilePickerResult>[];
    final String caption = _captionController.text.trim();

    for (int i = 0; i < result.length; i++) {
      final PlatformFile file = result[i];
      final String? filePath = file.path;
      Uint8List? fileBytes;
      if (kIsWeb || filePath == null || filePath.isEmpty) {
        try {
          fileBytes = await file.readAsBytes();
        } catch (_) {}
      }

      final int fileSize =
          fileBytes?.length ??
          (filePath != null ? (await file.length() ?? 0) : 0);

      pickerResults.add(
        M3FilePickerResult(
          filePath: filePath,
          fileBytes: fileBytes,
          fileName: file.name,
          fileSize: fileSize,
          mediaSubtype: _sendAsDocument ? 'document' : mediaSubtype,
          caption: i == 0 ? caption : null,
          sendAsDocument: _sendAsDocument,
        ),
      );
    }

    if (pickerResults.isEmpty) return;
    if (!mounted) return;
    Navigator.of(context).pop(pickerResults);
  }

  Future<void> _sendSelected() async {
    if (_selectedAssets.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    HapticService.confirm();

    final List<M3FilePickerResult> results = <M3FilePickerResult>[];
    final String caption = _captionController.text.trim();

    for (int i = 0; i < _selectedAssets.length; i++) {
      final AssetEntity asset = _selectedAssets[i];
      File? file = asset.type == AssetType.video
          ? (await asset.originFile ?? await asset.file)
          : (await asset.file ?? await asset.originFile);
      Uint8List? bytes;
      if (file == null) {
        try {
          bytes = await asset.originBytes;
        } catch (_) {}
      }
      if (file != null || (bytes != null && bytes.isNotEmpty)) {
        final int fileSize = file != null ? await file.length() : bytes!.length;
        final String fileName = _resolvePickedAssetFilename(asset, file);
        final String mediaSubtype = _sendAsDocument
            ? 'document'
            : (asset.type == AssetType.video ? 'video' : 'photo');

        results.add(
          M3FilePickerResult(
            filePath: file?.path,
            fileBytes: bytes,
            fileName: fileName,
            fileSize: fileSize,
            mediaSubtype: mediaSubtype,
            caption: i == 0 && caption.isNotEmpty ? caption : null,
            sendAsDocument: _sendAsDocument,
          ),
        );
      }
    }

    if (!mounted) return;
    if (results.isNotEmpty) {
      Navigator.of(context).pop(results);
    } else {
      setState(() => _isSending = false);
      AppToast.showError(context, context.l10n.filePickerUploadError);
    }
  }

  Future<void> _previewAsset(int index) async {
    HapticService.tap();
    final M3FilePickerResult? single = await Navigator.of(context)
        .push<M3FilePickerResult>(
          MaterialPageRoute<M3FilePickerResult>(
            builder: (_) => _RecentPreviewScreen(
              assets: _recentAssets,
              initialIndex: index,
              selectedAssets: _selectedAssets,
              onToggle: (AssetEntity asset) {
                _toggleAssetSelection(asset);
              },
            ),
          ),
        );

    if (!mounted) return;
    if (single != null) {
      Navigator.of(context).pop(<M3FilePickerResult>[single]);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool hasSelection = _selectedAssets.isNotEmpty;
    final bool isRu = context.l10n.localeName == 'ru';
    final bool hasPoll =
        widget.onSubmitInteractive != null || widget.onOpenInteractive != null;
    final bool hasLocation =
        widget.onShareLiveLocation != null || widget.onShareLocation != null;
    final bool hasScheduled =
        widget.showScheduledMessages || widget.onScheduledMessages != null;
    final bool scheduledInTopDock = !hasPoll && hasScheduled;
    final List<
      ({
        IconData icon,
        String label,
        Color badgeBg,
        Color badgeFg,
        VoidCallback onTap,
      })
    >
    secondaryActions = [
      if (hasLocation)
        (
          icon: Icons.location_on_rounded,
          label: isRu ? 'Геопозиция' : 'Location',
          badgeBg: scheme.primaryContainer,
          badgeFg: scheme.onPrimaryContainer,
          onTap: _openShareLocation,
        ),
      if (hasScheduled && !scheduledInTopDock)
        (
          icon: Icons.schedule_rounded,
          label: isRu
              ? (hasLocation
                    ? 'Отложенные'
                    : context.l10n.inboxScheduledMessages)
              : 'Scheduled',
          badgeBg: scheme.secondaryContainer,
          badgeFg: scheme.onSecondaryContainer,
          onTap: _openScheduledMessages,
        ),
    ];
    final bool hasExtraRow = secondaryActions.isNotEmpty;

    final Widget homeView = Column(
      children: <Widget>[
            // ── M3E Connected Category Dock ─────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(14, 4, 14, hasExtraRow ? 6 : 10),
              child: Builder(
                builder: (BuildContext context) {
                  final List<Widget> pills = <Widget>[];
                  final List<
                    ({
                      IconData icon,
                      String label,
                      Color tileColor,
                      Color badgeColor,
                      Color iconColor,
                      Color textColor,
                      VoidCallback onTap,
                    })
                  >
                  specs = [
                    (
                      icon: Icons.photo_library_rounded,
                      label: context.l10n.filePickerGallery,
                      tileColor: scheme.primaryContainer,
                      badgeColor: scheme.primary.withValues(alpha: 0.14),
                      iconColor: scheme.onPrimaryContainer,
                      textColor: scheme.onPrimaryContainer,
                      onTap: _openFullGallery,
                    ),
                    (
                      icon: Icons.insert_drive_file_rounded,
                      label: context.l10n.filePickerDocument,
                      tileColor: scheme.surfaceContainerHigh,
                      badgeColor: scheme.secondaryContainer,
                      iconColor: scheme.onSecondaryContainer,
                      textColor: scheme.onSurface,
                      onTap: () => _pickFile(
                        type: FileType.custom,
                        allowedExtensions: const <String>[
                          'pdf',
                          'doc',
                          'docx',
                          'xls',
                          'xlsx',
                          'txt',
                          'zip',
                          'apk',
                        ],
                        mediaSubtype: 'media',
                      ),
                    ),
                    (
                      icon: Icons.music_note_rounded,
                      label: context.l10n.filePickerAudio,
                      tileColor: scheme.surfaceContainerHigh,
                      badgeColor: scheme.tertiaryContainer,
                      iconColor: scheme.onTertiaryContainer,
                      textColor: scheme.onSurface,
                      onTap: () => _pickFile(
                        type: FileType.audio,
                        mediaSubtype: 'media',
                      ),
                    ),
                    if (hasPoll)
                      (
                        icon: Icons.poll_rounded,
                        label: context.l10n.interactivePoll,
                        tileColor: scheme.surfaceContainerHigh,
                        badgeColor: scheme.primaryContainer,
                        iconColor: scheme.onPrimaryContainer,
                        textColor: scheme.onSurface,
                        onTap: () => _openInteractive('poll'),
                      )
                    else if (scheduledInTopDock)
                      (
                        icon: Icons.schedule_rounded,
                        label: isRu ? 'Отложенные' : 'Scheduled',
                        tileColor: scheme.surfaceContainerHigh,
                        badgeColor: scheme.secondaryContainer,
                        iconColor: scheme.onSecondaryContainer,
                        textColor: scheme.onSurface,
                        onTap: _openScheduledMessages,
                      ),
                  ];

                  for (int i = 0; i < specs.length; i++) {
                    final spec = specs[i];
                    final BorderRadius radius = BorderRadius.horizontal(
                      left: Radius.circular(i == 0 ? 20 : 8),
                      right: Radius.circular(i == specs.length - 1 ? 20 : 8),
                    );
                    pills.add(
                      Expanded(
                        child: _CategoryActionPill(
                          icon: spec.icon,
                          label: spec.label,
                          color: spec.tileColor,
                          badgeColor: spec.badgeColor,
                          iconColor: spec.iconColor,
                          textColor: spec.textColor,
                          borderRadius: radius,
                          onTap: spec.onTap,
                        ),
                      ),
                    );
                    if (i < specs.length - 1) {
                      pills.add(const SizedBox(width: 4));
                    }
                  }
                  return Row(children: pills);
                },
              ),
            ),

            if (hasExtraRow)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Row(
                  children: <Widget>[
                    for (int i = 0; i < secondaryActions.length; i++) ...<Widget>[
                      Expanded(
                        child: _SecondaryAttachTile(
                          icon: secondaryActions[i].icon,
                          label: secondaryActions[i].label,
                          badgeColor: secondaryActions[i].badgeBg,
                          iconColor: secondaryActions[i].badgeFg,
                          showChevron: secondaryActions.length == 1,
                          borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(i == 0 ? 18 : 8),
                            right: Radius.circular(
                              i == secondaryActions.length - 1 ? 18 : 8,
                            ),
                          ),
                          onTap: secondaryActions[i].onTap,
                        ),
                      ),
                      if (i < secondaryActions.length - 1)
                        const SizedBox(width: 4),
                    ],
                  ],
                ),
              ),

            // ── Recent Media Strip / Grid ──────────────────────────────
            if (!kIsWeb && _hasPermission) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 14, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        context.l10n.filePickerRecentMedia,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Material(
                        color: scheme.secondaryContainer.withValues(alpha: 0.72),
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticService.tap();
                            _openFullGallery();
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(11, 5, 7, 5),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    context.l10n.filePickerAllAlbums,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.labelMedium
                                        ?.copyWith(
                                          color: scheme.onSecondaryContainer,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: AppLoadingIndicator(size: 32))
                    : _recentAssets.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.photo_library_outlined,
                                size: 36,
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _isLimited
                                    ? context.l10n.filePickerLimitedPhotosOnly
                                    : context.l10n.filePickerNoRecentMedia,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: <Widget>[
                                  if (_isLimited)
                                    FilledButton.tonalIcon(
                                      onPressed: _manageLimitedSelection,
                                      icon: const Icon(
                                        Icons.add_photo_alternate_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        context.l10n.filePickerPickPhoto,
                                      ),
                                    ),
                                  FilledButton.tonalIcon(
                                    onPressed: _openCamera,
                                    icon: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.l10n.filePickerCamera),
                                  ),
                                  FilledButton.icon(
                                    onPressed: () => _pickFile(
                                      type: FileType.media,
                                      mediaSubtype: 'media',
                                    ),
                                    icon: const Icon(
                                      Icons.folder_open_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.l10n.filePickerExplorer),
                                  ),
                                  TextButton.icon(
                                    onPressed: _loadRecentMedia,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                    ),
                                    label: Text(context.l10n.commonRetry),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                            ),
                        // Camera tile at index 0, followed by recent assets
                        itemCount: _recentAssets.length + 1,
                        itemBuilder: (BuildContext context, int index) {
                          if (index == 0) {
                            return _CameraCaptureTile(
                              scheme: scheme,
                              onTap: _openCamera,
                            );
                          }
                          final int assetIndex = index - 1;
                          final AssetEntity asset = _recentAssets[assetIndex];
                          final int selectedIndex = _selectedAssets.indexWhere(
                            (a) => a.id == asset.id,
                          );
                          final bool isSelected = selectedIndex >= 0;

                          return _RecentAssetThumbnailTile(
                            asset: asset,
                            isSelected: isSelected,
                            selectedNumber: selectedIndex + 1,
                            scheme: scheme,
                            onTap: () => _previewAsset(assetIndex),
                            onToggleSelect: () => _toggleAssetSelection(asset),
                          );
                        },
                      ),
              ),
            ],
            if (!kIsWeb && !_hasPermission)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.photo_library_outlined,
                          size: 40,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.l10n.filePickerGalleryDeniedTitle,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.filePickerGalleryDeniedBody,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            OutlinedButton.icon(
                              onPressed: _openAppSettings,
                              icon: const Icon(
                                Icons.settings_outlined,
                                size: 16,
                              ),
                              label: Text(context.l10n.filePickerSettings),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _loadRecentMedia,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(context.l10n.commonRetry),
                            ),
                            FilledButton.icon(
                              onPressed: () => _pickFile(
                                type: FileType.media,
                                mediaSubtype: 'media',
                              ),
                              icon: const Icon(
                                Icons.folder_open_rounded,
                                size: 16,
                              ),
                              label: Text(context.l10n.filePickerExplorer),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ── Bottom Action / Send Bar ───────────────────────────────
            if (hasSelection)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: scheme.surface,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: TextField(
                              controller: _captionController,
                              style: TextStyle(color: scheme.onSurface),
                              decoration: InputDecoration(
                                filled: false,
                                hintText: context.l10n.filePickerCaptionHint,
                                hintStyle: TextStyle(
                                  color: scheme.onSurfaceVariant.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            _sendAsDocument
                                ? Icons.insert_drive_file_rounded
                                : Icons.photo_rounded,
                            color: _sendAsDocument
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                          tooltip: _sendAsDocument
                              ? context.l10n.filePickerAsFile
                              : context.l10n.filePickerAsPhoto,
                          onPressed: () {
                            HapticService.tap();
                            setState(() => _sendAsDocument = !_sendAsDocument);
                          },
                        ),
                        const SizedBox(width: 4),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: _isSending ? null : _sendSelected,
                          child: _isSending
                              ? AppLoadingIndicator(
                                  size: 18,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimary,
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(Icons.send_rounded, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${_selectedAssets.length}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
    );

    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double screenHeight = MediaQuery.sizeOf(context).height;
          final double maxAllowed = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : screenHeight * 0.90;
          final double desiredFraction = switch (_page) {
            _AttachmentSheetPage.home => hasExtraRow ? 0.54 : 0.50,
            _AttachmentSheetPage.location => screenHeight < 700 ? 0.78 : 0.58,
            _AttachmentSheetPage.albums => 0.80,
            _AttachmentSheetPage.scheduled => 0.78,
            _AttachmentSheetPage.interactive => 0.88,
          };
          final double targetHeight = (screenHeight * desiredFraction).clamp(
            220.0,
            maxAllowed,
          );

          final Widget activeChild = switch (_page) {
            _AttachmentSheetPage.home => KeyedSubtree(
              key: const ValueKey<String>('attach-home'),
              child: homeView,
            ),
            _AttachmentSheetPage.albums => KeyedSubtree(
              key: const ValueKey<String>('attach-albums'),
              child: MediaGridPicker(
                embedded: true,
                onBack: _goHome,
                onClose: () => Navigator.of(context).pop(),
                onSelected: _handleAlbumResults,
              ),
            ),
            _AttachmentSheetPage.interactive => KeyedSubtree(
              key: const ValueKey<String>('attach-interactive'),
              child: InteractiveComposerView(
                kind: 'poll',
                embedded: true,
                onBack: _goHome,
                onClose: () => Navigator.of(context).pop(),
                onSubmit: (String content) {
                  Navigator.of(context).pop();
                  unawaited(widget.onSubmitInteractive!(content));
                },
              ),
            ),
            _AttachmentSheetPage.location => KeyedSubtree(
              key: const ValueKey<String>('attach-location'),
              child: LiveLocationComposerView(
                onBack: _goHome,
                onClose: () => Navigator.of(context).pop(),
                onSelectDuration: (Duration duration) {
                  Navigator.of(context).pop();
                  unawaited(widget.onShareLiveLocation!(duration));
                },
              ),
            ),
            _AttachmentSheetPage.scheduled => KeyedSubtree(
              key: const ValueKey<String>('attach-scheduled'),
              child: ScheduledMessagesScreen(
                chatId: widget.chatId,
                onBack: _goHome,
                onClose: () => Navigator.of(context).pop(),
              ),
            ),
          };

          return AnimatedContainer(
            duration: context.reduceMotion
                ? Duration.zero
                : M3Durations.medium2,
            curve: M3SpringCurves.spatialDefault,
            height: targetHeight,
            child: AnimatedSwitcher(
              duration: context.reduceMotion
                  ? Duration.zero
                  : M3Durations.short4,
              switchInCurve: M3SpringCurves.effectsDefault,
              switchOutCurve: M3SpringCurves.effectsFast,
              layoutBuilder: (
                Widget? currentChild,
                List<Widget> previousChildren,
              ) {
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ...previousChildren,
                    ?currentChild,
                  ],
                );
              },
              child: activeChild,
            ),
          );
        },
      ),
    );
  }
}

class _CategoryActionPill extends StatefulWidget {
  const _CategoryActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.badgeColor,
    required this.iconColor,
    required this.textColor,
    required this.borderRadius,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color badgeColor;
  final Color iconColor;
  final Color textColor;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  State<_CategoryActionPill> createState() => _CategoryActionPillState();
}

class _CategoryActionPillState extends State<_CategoryActionPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return M3PressScale(
      pressed: _pressed,
      scale: 0.96,
      child: Material(
        color: widget.color,
        shape: RoundedSuperellipseBorder(borderRadius: widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: () {
            HapticService.tap();
            widget.onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: widget.badgeColor,
                    shape: AppRadii.superellipse(12),
                  ),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(
                      widget.icon,
                      color: widget.iconColor,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: widget.textColor,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryAttachTile extends StatefulWidget {
  const _SecondaryAttachTile({
    required this.icon,
    required this.label,
    required this.badgeColor,
    required this.iconColor,
    required this.borderRadius,
    required this.onTap,
    this.showChevron = false,
  });

  final IconData icon;
  final String label;
  final Color badgeColor;
  final Color iconColor;
  final BorderRadius borderRadius;
  final VoidCallback onTap;
  final bool showChevron;

  @override
  State<_SecondaryAttachTile> createState() => _SecondaryAttachTileState();
}

class _SecondaryAttachTileState extends State<_SecondaryAttachTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return M3PressScale(
      pressed: _pressed,
      scale: 0.97,
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedSuperellipseBorder(borderRadius: widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: widget.badgeColor,
                    shape: AppRadii.superellipse(10),
                  ),
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(widget.icon, size: 16, color: widget.iconColor),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.showChevron)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraCaptureTile extends StatelessWidget {
  const _CameraCaptureTile({required this.scheme, required this.onTap});

  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: AppShape.mediaBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            DecoratedBox(
              decoration: ShapeDecoration(
                color: scheme.primaryContainer,
                shape: AppRadii.superellipse(14),
              ),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: scheme.onPrimaryContainer,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.l10n.filePickerCamera,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentAssetThumbnailTile extends StatefulWidget {
  const _RecentAssetThumbnailTile({
    required this.asset,
    required this.isSelected,
    required this.selectedNumber,
    required this.scheme,
    required this.onTap,
    required this.onToggleSelect,
  });

  final AssetEntity asset;
  final bool isSelected;
  final int selectedNumber;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final VoidCallback onToggleSelect;

  @override
  State<_RecentAssetThumbnailTile> createState() =>
      _RecentAssetThumbnailTileState();
}

class _RecentAssetThumbnailTileState extends State<_RecentAssetThumbnailTile> {
  late Future<Uint8List?> _thumbFuture;

  @override
  void initState() {
    super.initState();
    _thumbFuture = widget.asset.thumbnailDataWithSize(
      const ThumbnailSize(250, 250),
    );
  }

  @override
  void didUpdateWidget(covariant _RecentAssetThumbnailTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) {
      _thumbFuture = widget.asset.thumbnailDataWithSize(
        const ThumbnailSize(250, 250),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AssetEntity asset = widget.asset;
    final bool isSelected = widget.isSelected;
    final int selectedNumber = widget.selectedNumber;
    final ColorScheme scheme = widget.scheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          GestureDetector(
            onTap: widget.onTap,
            child: FutureBuilder<Uint8List?>(
              future: _thumbFuture,
              builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) {
                if (snap.connectionState == ConnectionState.done &&
                    snap.data != null) {
                  return LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      final double dpr = MediaQuery.devicePixelRatioOf(context);
                      final double logicalWidth = constraints.maxWidth.isFinite
                          ? constraints.maxWidth
                          : 120.0;
                      final int cacheWidth = (logicalWidth * dpr)
                          .round()
                          .clamp(64, 250);
                      return Image.memory(
                        snap.data!,
                        fit: BoxFit.cover,
                        cacheWidth: cacheWidth,
                      );
                    },
                  );
                }
                return Container(color: scheme.surfaceContainerHighest);
              },
            ),
          ),
          if (asset.type == AssetType.video)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.scrim.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.videocam_rounded,
                      color: scheme.onSurface,
                      size: 11,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _formatDuration(asset.duration),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: widget.onToggleSelect,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? scheme.primary
                      : scheme.surface.withValues(alpha: 0.45),
                  border: Border.all(
                    color: isSelected ? scheme.primary : scheme.onSurface,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: isSelected
                      ? Text(
                          '$selectedNumber',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final int minutes = seconds ~/ 60;
    final int remaining = seconds % 60;
    return '$minutes:${remaining.toString().padLeft(2, '0')}';
  }
}

/// Fullscreen zoomable preview for recent photos right from the attachment bottom sheet.
class _RecentPreviewScreen extends StatefulWidget {
  const _RecentPreviewScreen({
    required this.assets,
    required this.initialIndex,
    required this.selectedAssets,
    required this.onToggle,
  });

  final List<AssetEntity> assets;
  final int initialIndex;
  final List<AssetEntity> selectedAssets;
  final ValueChanged<AssetEntity> onToggle;

  @override
  State<_RecentPreviewScreen> createState() => _RecentPreviewScreenState();
}

class _RecentPreviewScreenState extends State<_RecentPreviewScreen> {
  late final PageController _pageController;
  late int _currentIndex;
  final TextEditingController _captionController = CustomEmojiTextController();
  static const int _maxPreviewCacheEntries = 8;
  final Map<String, Future<Uint8List?>> _previewFutures =
      <String, Future<Uint8List?>>{};
  bool _sendAsDocument = false;

  Future<Uint8List?> _getPreviewFuture(AssetEntity asset) {
    final Future<Uint8List?>? existing = _previewFutures.remove(asset.id);
    if (existing != null) {
      _previewFutures[asset.id] = existing;
      return existing;
    }
    final Future<Uint8List?> future = asset.thumbnailDataWithSize(
      const ThumbnailSize(1920, 1920),
    );
    _previewFutures[asset.id] = future;
    if (_previewFutures.length > _maxPreviewCacheEntries) {
      _previewFutures.remove(_previewFutures.keys.first);
    }
    return future;
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _previewFutures.clear();
    _pageController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Size screenSize = MediaQuery.sizeOf(context);
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final int targetCacheWidth =
        (((screenSize.width * dpr * 1.5) / 256).ceil() * 256).clamp(1280, 1920);
    final AssetEntity currentAsset = widget.assets[_currentIndex];
    final int selectIndex = widget.selectedAssets.indexWhere(
      (a) => a.id == currentAsset.id,
    );
    final bool isSelected = selectIndex >= 0;

    return Scaffold(
      backgroundColor: scheme.scrim,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            PageView.builder(
              controller: _pageController,
              itemCount: widget.assets.length,
              onPageChanged: (int index) {
                setState(() => _currentIndex = index);
              },
              itemBuilder: (BuildContext context, int index) {
                final AssetEntity asset = widget.assets[index];
                return Center(
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: FutureBuilder<Uint8List?>(
                      future: _getPreviewFuture(asset),
                      builder:
                          (
                            BuildContext context,
                            AsyncSnapshot<Uint8List?> snap,
                          ) {
                            if (snap.connectionState == ConnectionState.done &&
                                snap.data != null) {
                              return Image.memory(
                                snap.data!,
                                fit: BoxFit.contain,
                                cacheWidth: targetCacheWidth,
                              );
                            }
                            return const Center(
                              child: AppLoadingIndicator(size: 36),
                            );
                          },
                    ),
                  ),
                );
              },
            ),
            // Header bar
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: Row(
                children: <Widget>[
                  IconButton.filledTonal(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      context.l10n.filePickerCounter(
                        _currentIndex + 1,
                        widget.assets.length,
                      ),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      HapticService.tap();
                      widget.onToggle(currentAsset);
                      setState(() {});
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? scheme.primary
                            : scheme.surface.withValues(alpha: 0.5),
                        border: Border.all(
                          color: isSelected ? scheme.primary : scheme.onSurface,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: isSelected
                            ? Text(
                                '${selectIndex + 1}',
                                style: TextStyle(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Bottom bar
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: <Color>[
                      scheme.scrim.withValues(alpha: 0.95),
                      scheme.scrim.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: TextField(
                          controller: _captionController,
                          style: TextStyle(color: scheme.onSurface),
                          decoration: InputDecoration(
                            hintText: context.l10n.filePickerCaptionHint,
                            hintStyle: TextStyle(
                              color: scheme.onSurface.withValues(alpha: 0.6),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(
                        _sendAsDocument
                            ? Icons.insert_drive_file_rounded
                            : Icons.photo_rounded,
                        color: _sendAsDocument
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                      tooltip: _sendAsDocument
                          ? context.l10n.filePickerAsFile
                          : context.l10n.filePickerAsPhoto,
                      onPressed: () {
                        HapticService.tap();
                        setState(() => _sendAsDocument = !_sendAsDocument);
                      },
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(14),
                      ),
                      onPressed: () async {
                        HapticService.confirm();
                        File? file = currentAsset.type == AssetType.video
                            ? (await currentAsset.originFile ??
                                  await currentAsset.file)
                            : (await currentAsset.file ??
                                  await currentAsset.originFile);
                        Uint8List? bytes;
                        if (file == null) {
                          try {
                            bytes = await currentAsset.originBytes;
                          } catch (_) {}
                        }
                        if (file == null && (bytes == null || bytes.isEmpty)) {
                          if (context.mounted) Navigator.of(context).pop();
                          return;
                        }
                        final int fileSize = file != null
                            ? await file.length()
                            : bytes!.length;
                        final String fileName = _resolvePickedAssetFilename(
                          currentAsset,
                          file,
                        );
                        final M3FilePickerResult single = M3FilePickerResult(
                          filePath: file?.path,
                          fileBytes: bytes,
                          fileName: fileName,
                          fileSize: fileSize,
                          mediaSubtype: _sendAsDocument
                              ? 'document'
                              : (currentAsset.type == AssetType.video
                                    ? 'video'
                                    : 'photo'),
                          caption: _captionController.text.trim().isNotEmpty
                              ? _captionController.text.trim()
                              : null,
                          sendAsDocument: _sendAsDocument,
                        );
                        if (context.mounted) {
                          Navigator.of(context).pop(single);
                        }
                      },
                      child: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
