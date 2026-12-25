part of 'message_bubble.dart';

extension _MessageBubbleMedia on MessageBubble {
  Widget _buildStickerContent(
    BuildContext context,
    ColorScheme scheme, {
    required WidgetRef ref,
    double radius = 16.0,
  }) {
    final String stickerUrl = sticker?.resolvedUrl.trim() ?? '';
    final String mediaResolved = (mediaUrl ?? '').trim().isNotEmpty
        ? ApiConstants.resolve(mediaUrl!.trim())
        : '';
    final String url = stickerUrl.isNotEmpty ? stickerUrl : mediaResolved;
    final bool isAnimated =
        sticker?.isAnimated == true ||
        (sticker?.mediaType ?? '').contains('video') ||
        (sticker?.mediaType ?? '').contains('webm') ||
        url.endsWith('.webm') ||
        url.endsWith('.mp4');

    return Semantics(
      label: 'Стикер',
      child: InkWell(
        onTap: () {
          HapticService.tap();
          if (onStickerTap != null) {
            onStickerTap!();
          } else if (sticker != null) {
            StickerSetDetailsSheet.showForSticker(
              context,
              stickerId: sticker!.id,
              knownSetId: sticker!.setId,
            );
          }
        },
        onDoubleTap: onReactionTap != null
            ? () {
                final String emoji = ref
                    .read(uiSettingsProvider)
                    .doubleTapReactionEmoji
                    .trim();
                if (emoji.isEmpty) return;
                TriSync.reaction(ref: ref, context: context);
                onReactionTap!(emoji);
              }
            : null,
        onLongPress: onLongPress != null
            ? () {
                HapticService.confirm();
                onLongPress!();
              }
            : null,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          // Borderless with transparent background (no container box, no border, no outline)
          color: Colors.transparent,
          constraints: const BoxConstraints(
            maxWidth: 190,
            maxHeight: 190,
            minWidth: 100,
            minHeight: 100,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              // Sticker media content
              ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: url.isEmpty
                    ? Center(
                        child: Text(
                          sticker?.emoji.isNotEmpty == true
                              ? sticker!.emoji
                              : '🖼️',
                          style: const TextStyle(fontSize: 48),
                        ),
                      )
                    : isAnimated
                    ? DeferredHeavySlot(
                        width: 190,
                        height: 190,
                        borderRadius: BorderRadius.circular(radius),
                        placeholder: Center(
                          child: Text(
                            sticker?.emoji.isNotEmpty == true
                                ? sticker!.emoji
                                : '🖼️',
                            style: const TextStyle(fontSize: 48),
                          ),
                        ),
                        builder: (_) => StickerVideoPlayer(url: url),
                      )
                    : CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.contain,
                        memCacheWidth: 400,
                        memCacheHeight: 400,
                        placeholder: (_, _) => AppLoadingIndicator(
                          size: 24,
                          color: scheme.primary.withValues(alpha: 0.4),
                        ),
                        errorWidget: (_, _, _) => Center(
                          child: Text(
                            sticker?.emoji.isNotEmpty == true
                                ? sticker!.emoji
                                : '🖼️',
                            style: const TextStyle(fontSize: 48),
                          ),
                        ),
                      ),
              ),

              // Floating translucent time badge
              Positioned(
                bottom: 4,
                right: 4,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.scrim.withValues(alpha: 0.56),
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (expiresAt != null) ...<Widget>[
                          SelfDestructCountdownPill(
                            expiresAt: expiresAt!,
                            color: scheme.onPrimary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          formattedTime,
                          style: AppTypography.tabular(
                            Theme.of(context).textTheme.labelSmall ??
                                const TextStyle(fontSize: 11),
                          ).copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (isMine) ...<Widget>[
                          const SizedBox(width: 3),
                          if (isFailed)
                            Icon(
                              Icons.error_outline_rounded,
                              size: 12,
                              color: scheme.error,
                            )
                          else if (isSending)
                            Icon(
                              Icons.access_time_rounded,
                              size: 11,
                              color: scheme.onPrimary.withValues(alpha: 0.85),
                            )
                          else
                            Icon(
                              isRead
                                  ? Icons.done_all_rounded
                                  : Icons.done_rounded,
                              size: 12,
                              color: scheme.onPrimary,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Sending spinner
              if (isSending)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surface.withValues(alpha: 0.38),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: AppLoadingIndicator(size: 28, color: scheme.primary),
                  ),
                ),

              // Failed icon
              if (isFailed)
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    onPressed: onRetrySend,
                    icon: Icon(Icons.refresh_rounded, color: scheme.error),
                    tooltip: context.l10n.secretRetry,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCircleVideoContent(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme, {
    required WidgetRef ref,
    required int chatId,
    required WebSocketClient wsClient,
    required E2eeService e2eeService,
  }) {
    const double circleSize = 180;
    return Semantics(
      label: context.l10n.chatCircleVideo,
      child: SizedBox(
        width: circleSize,
        height: circleSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DeferredHeavySlot(
              width: circleSize,
              height: circleSize,
              borderRadius: BorderRadius.circular(circleSize / 2),
              placeholder: const SizedBox.expand(),
              builder: (_) => CircleVideoInlinePlayer(
                videoUrl: mediaUrl!,
                durationSeconds: mediaDuration ?? 0,
                isMine: isMine,
                isE2ee: isE2ee,
                isEdited: isEdited,
                isDeleted: isDeleted,
                isRead: isRead,
                isSending: isSending,
                isFailed: isFailed,
                formattedTime: formattedTime,
                scheme: scheme,
                textTheme: textTheme,
                chatId: chatId,
                wsClient: wsClient,
                e2eeFileKey: e2eeFileKey,
                expiresAt: expiresAt,
                onLongPress: onLongPressMedia,
                performanceTier: ref.watch(
                  adaptivePerformanceProvider.select((s) => s.tier),
                ),
              ),
            ),
            if (isSending || isFailed)
              Positioned.fill(
                child: ClipOval(
                  child: UploadProgressOverlay(
                    stage:
                        uploadTask?.stage ??
                        (isFailed ? UploadStage.failed : UploadStage.uploading),
                    metrics: uploadTask?.metrics,
                    queuePosition: uploadQueuePosition,
                    progress: uploadProgress,
                    bytesSent: uploadBytesSent,
                    totalBytes: uploadTotalBytes ?? mediaSize,
                    isMine: isMine,
                    scheme: scheme,
                    isCircle: true,
                    onRetry: isMine && onRetrySend != null ? onRetrySend : null,
                    onCancel: isMine && localId != null
                        ? () {
                            HapticService.destructive();
                            ref
                                .read(uploadQueueProvider.notifier)
                                .cancel(localId!);
                          }
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _mediaPreview(
    BuildContext context, {
    required WidgetRef ref,
    required ColorScheme scheme,
    required TextTheme textTheme,
    required Color textColor,
    required int chatId,
    required WebSocketClient wsClient,
    required E2eeService e2eeService,
    double radius = 12.0,
    bool embeddedInBubble = false,
  }) {
    if (isVoice && mediaUrl != null && mediaUrl!.trim().isNotEmpty) {
      return InkWell(
        onTap: onOpenMedia,
        onLongPress: onLongPressMedia,
        borderRadius: BorderRadius.circular(radius),
        child: VoiceMessagePlayer(
          e2eeFileKey: e2eeFileKey,
          audioUrl: mediaUrl!,
          durationSeconds: mediaDuration ?? 0,
          isMine: isMine,
          scheme: scheme,
          chatId: chatId,
          wsClient: wsClient,
        ),
      );
    }

    if (MediaAlbum.isAlbum(mediaLabel) && mediaUrl != null) {
      return DeferredHeavySlot(
        height: 230,
        borderRadius: BorderRadius.circular(radius),
        placeholder: const SizedBox.expand(),
        builder: (_) => MediaAlbumBubble(
          url: mediaUrl!,
          wsClient: wsClient,
          fileKey: e2eeFileKey,
          encrypted: isE2ee,
          localBytes: uploadTask?.bytes,
        ),
      );
    }

    if (mediaIsImage) {
      final urls = mediaUrls;
      if (urls.length > 1) {
        return DeferredHeavySlot(
          height: 196,
          borderRadius: BorderRadius.circular(radius),
          placeholder: const SizedBox.expand(),
          builder: (_) => MediaCarousel(
            urls: urls,
            scheme: scheme,
            textStyle:
                textTheme.bodySmall?.copyWith(color: textColor) ??
                const TextStyle(),
            isMine: isMine,
            chatId: chatId,
            isE2ee: isE2ee,
            e2eeFileKey: e2eeFileKey,
            onOpenMedia: onOpenMedia,
            onLongPressMedia: onLongPressMedia,
            radius: radius,
          ),
        );
      }
      final Widget imageWidget;
      const double bubbleMaxHeight = 320.0;
      const double bubbleMinHeight = 160.0;
      if (isSending &&
          uploadTask?.bytes != null &&
          uploadTask!.bytes!.isNotEmpty) {
        imageWidget = ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: bubbleMinHeight,
            maxHeight: bubbleMaxHeight,
          ),
          child: Image.memory(
            uploadTask!.bytes!,
            width: double.infinity,
            // Full-resolution decode of a 12 MP photo is ~48 MB of RGBA for a
            // bubble that never exceeds the screen width.
            cacheWidth:
                (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context))
                    .round(),
            fit: BoxFit.cover,
          ),
        );
      } else if (isSending &&
          uploadTask?.filePath != null &&
          uploadTask!.filePath.isNotEmpty) {
        final File localFile = File(uploadTask!.filePath);
        imageWidget = ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: bubbleMinHeight,
            maxHeight: bubbleMaxHeight,
          ),
          child: Image.file(
            localFile,
            width: double.infinity,
            cacheWidth:
                (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context))
                    .round(),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => WsCachedImage(
              e2eeFileKey: e2eeFileKey,
              mediaUrl: urls.first,
              chatId: chatId,
              isE2ee: isE2ee,
              width: double.infinity,
              height: bubbleMaxHeight,
              fit: BoxFit.cover,
            ),
          ),
        );
      } else {
        imageWidget = ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: bubbleMinHeight,
            maxHeight: bubbleMaxHeight,
          ),
          child: WsCachedImage(
            e2eeFileKey: e2eeFileKey,
            mediaUrl: urls.first,
            chatId: chatId,
            isE2ee: isE2ee,
            width: double.infinity,
            height: bubbleMaxHeight,
            fit: BoxFit.cover,
            placeholder: (BuildContext context) => SizedBox(
              width: double.infinity,
              height: bubbleMaxHeight,
              child: Center(
                child: AppLoadingIndicator(
                  color: isMine ? scheme.onPrimary : scheme.primary,
                ),
              ),
            ),
            errorWidget: (BuildContext context, Object error) {
              return Container(
                width: double.infinity,
                height: bubbleMaxHeight,
                alignment: Alignment.center,
                color: isMine
                    ? scheme.onPrimary.withValues(alpha: 0.12)
                    : scheme.surfaceContainerHigh,
                child: Semantics(
                  label: context.l10n.chatImageUnavailable,
                  child: Text(
                    context.l10n.chatImageUnavailable,
                    style: textTheme.bodySmall?.copyWith(color: textColor),
                  ),
                ),
              );
            },
          ),
        );
      }

      return Stack(
        children: [
          InkWell(
            onTap: onOpenMedia,
            onLongPress: onLongPressMedia,
            borderRadius: BorderRadius.circular(radius),
            child: MediaHero(
              tag: messageData != null && messageData!.id > 0 && !isSending
                  ? chatMediaHeroTag(chatId, messageData!.id)
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: imageWidget,
              ),
            ),
          ),
          if (isSending || isFailed)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: UploadProgressOverlay(
                  stage:
                      uploadTask?.stage ??
                      (isFailed ? UploadStage.failed : UploadStage.uploading),
                  metrics: uploadTask?.metrics,
                  queuePosition: uploadQueuePosition,
                  progress: uploadProgress,
                  bytesSent: uploadBytesSent,
                  totalBytes: uploadTotalBytes ?? mediaSize,
                  isMine: isMine,
                  scheme: scheme,
                  isCircle: false,
                  onRetry: isMine && onRetrySend != null ? onRetrySend : null,
                  onCancel: isMine && localId != null
                      ? () {
                          HapticService.destructive();
                          ref
                              .read(uploadQueueProvider.notifier)
                              .cancel(localId!);
                        }
                      : null,
                ),
              ),
            ),
        ],
      );
    }

    final FileTypeInfo typeInfo = FileTypeDetector.detect(
      fileName: mediaLabel ?? mediaUrl ?? 'file',
      mimeType: messageData?.mediaType,
    );
    if (typeInfo.isVideo &&
        messageData?.mediaType != 'document' &&
        !isSending &&
        !isFailed) {
      return VideoMessagePreview(
        url: mediaUrl!,
        fileKey: e2eeFileKey,
        mimeType: messageData?.mediaType?.startsWith('video/') == true
            ? messageData!.mediaType
            : null,
        duration: messageData?.mediaDuration,
        name: mediaLabel,
        heroTag: messageData != null && messageData!.id > 0 && !isSending
            ? chatMediaHeroTag(chatId, messageData!.id)
            : null,
        borderRadius: radius,
        onOpen: onOpenMedia,
        onLongPress: onLongPressMedia,
      );
    }

    final double p = (uploadProgress ?? 0.0).clamp(0.0, 1.0);
    final UploadStage effectiveStage =
        (isFailed || uploadTask?.stage == UploadStage.failed)
        ? UploadStage.failed
        : (uploadTask?.stage ?? UploadStage.uploading);
    final bool isBusyStage =
        effectiveStage == UploadStage.processing ||
        effectiveStage == UploadStage.sendingMessage;

    final String progressSubtitle = formatUploadStageLabel(
      context,
      stage: effectiveStage,
      metrics: uploadTask?.metrics,
      queuePosition: uploadQueuePosition,
      progress: p,
      bytesSent: uploadBytesSent,
      totalBytes: uploadTotalBytes ?? mediaSize,
      formatSize: FileTypeDetector.formatFileSize,
    );

    final String normalSubtitle;
    if (mediaSize != null && mediaSize! > 0) {
      normalSubtitle =
          '${typeInfo.label} · ${FileTypeDetector.formatFileSize(mediaSize!)}';
    } else {
      normalSubtitle = '${typeInfo.label} · ${context.l10n.chatTapToPreview}';
    }

    final double iconCorner = (radius * 0.8).clamp(8.0, 14.0);
    final Color accentColor = isMine ? textColor : scheme.primary;

    return Container(
      width: embeddedInBubble ? double.infinity : 252,
      padding: embeddedInBubble
          ? const EdgeInsets.fromLTRB(12, 10, 10, 4)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: embeddedInBubble
          ? null
          : ShapeDecoration(
              color: isMine
                  ? scheme.onPrimaryContainer.withValues(alpha: 0.08)
                  : scheme.surfaceContainerHigh,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (isFailed)
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.errorContainer,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(iconCorner),
                    ),
                  ),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      Icons.error_outline_rounded,
                      color: scheme.onErrorContainer,
                      size: 22,
                    ),
                  ),
                )
              else if (isSending)
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(iconCorner),
                    ),
                  ),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Center(
                      child: effectiveStage == UploadStage.queued
                          ? Icon(
                              Icons.hourglass_top_rounded,
                              size: 20,
                              color: accentColor,
                            )
                          : AppLoadingIndicator(
                              size: 24,
                              color: accentColor,
                            ),
                    ),
                  ),
                )
              else
                Material(
                  color: accentColor.withValues(alpha: 0.12),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(iconCorner),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onOpenMedia,
                    onLongPress: onLongPressMedia,
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        getIconDataByName(
                          FileTypeDetector.detect(
                            fileName: mediaLabel ?? '',
                          ).icon,
                        ),
                        color: accentColor,
                        size: 21,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: (isSending || isFailed) ? null : onOpenMedia,
                  onLongPress: (isSending || isFailed)
                      ? null
                      : onLongPressMedia,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          (mediaLabel ?? context.l10n.chatOpenAttachment)
                                  .trim()
                                  .isEmpty
                              ? context.l10n.chatOpenAttachment
                              : mediaLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (isSending || isFailed)
                              ? progressSubtitle
                              : normalSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.tabular(
                            textTheme.labelSmall ??
                                const TextStyle(fontSize: 11),
                          ).copyWith(
                            color: isFailed
                                ? scheme.error
                                : (isMine
                                      ? textColor.withValues(alpha: 0.78)
                                      : scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (isSending && isMine && localId != null)
                IconButton(
                  tooltip: context.l10n.commonCancel,
                  icon: Icon(
                    Icons.close_rounded,
                    color: accentColor,
                    size: 19,
                  ),
                  onPressed: () {
                    HapticService.destructive();
                    ref.read(uploadQueueProvider.notifier).cancel(localId!);
                  },
                )
              else if (!isSending && !isFailed) ...[
                const SizedBox(width: 2),
                IconButton(
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: isMine ? textColor : scheme.onSurfaceVariant,
                    size: 20,
                  ),
                  onPressed: onOpenMedia,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ],
          ),
          if (isFailed) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                if (onRetrySend != null)
                  FilledButton.tonalIcon(
                    onPressed: onRetrySend,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(context.l10n.commonRetry),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                      backgroundColor: scheme.errorContainer,
                      foregroundColor: scheme.onErrorContainer,
                    ),
                  ),
                if (isMine && localId != null)
                  FilledButton.tonal(
                    onPressed: () {
                      HapticService.destructive();
                      ref.read(uploadQueueProvider.notifier).cancel(localId!);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                      backgroundColor: scheme.surface.withValues(alpha: 0.55),
                      foregroundColor: textColor,
                    ),
                    child: Text(context.l10n.commonCancel),
                  ),
              ],
            ),
          ] else if (isSending) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AppLoadingIndicator(
                value: isBusyStage
                    ? null
                    : (effectiveStage == UploadStage.queued
                          ? 0.0
                          : (p > 0.01 ? p : null)),
                minHeight: 4,
                backgroundColor: accentColor.withValues(alpha: 0.2),
                color: accentColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnframedMessage(
    BuildContext context, {
    required WidgetRef ref,
    required NotoEmoji? emoji,
    required String caption,
    required List<Widget> header,
    required ColorScheme scheme,
    required TextTheme textTheme,
    required Color bubbleColor,
    required Color textColor,
    required double radius,
  }) {
    final hasCaption = emoji == null && caption.trim().isNotEmpty;
    final visual =
        mediaIsImage ||
        (messageData?.mediaType ?? '').startsWith('video/') ||
        FileTypeDetector.detect(fileName: mediaLabel ?? mediaUrl ?? '').isVideo;
    final width = MediaQuery.sizeOf(context).width > 600
        ? 320.0
        : MediaQuery.sizeOf(context).width * .78;
    Widget footer() => MessageBubbleFooter(
      isMine: isMine,
      isE2ee: isE2ee,
      isEdited: isEdited,
      isDeleted: false,
      isRead: isRead,
      isSending: isSending,
      isFailed: isFailed,
      meshDeliveryStatus: meshDeliveryStatus,
      onRetrySend: onRetrySend,
      formattedTime: formattedTime,
      scheme: scheme,
      textTheme: textTheme,
      expiresAt: expiresAt,
    );
    // Only media that fills the bubble edge to edge needs the clip. A voice
    // message or a file card without a caption stays inside the rounded shape.
    final clipsMedia = hasCaption || visual || MediaAlbum.isAlbum(mediaLabel);
    final Widget body;
    if (emoji != null) {
      body = Column(
        key: const ValueKey<String>('standalone-emoji'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ...header,
          NotoMessageEmoji(emoji: emoji),
          if (!hideFooter)
            Padding(padding: const EdgeInsets.only(top: 4), child: footer()),
        ],
      );
    } else {
      final media = _mediaPreview(
        context,
        ref: ref,
        scheme: scheme,
        textTheme: textTheme,
        textColor: textColor,
        chatId: chatId,
        wsClient: ref.watch(webSocketClientProvider),
        e2eeService: ref.watch(e2eeServiceProvider),
        radius: hasCaption || mediaIsImage ? 0 : radius,
        embeddedInBubble: !hasCaption && !visual,
      );
      body = SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(mainAxisSize: MainAxisSize.min, children: header),
              ),
            Material(
              key: ValueKey<String>(
                hasCaption
                    ? 'attachment-with-caption'
                    : 'attachment-without-caption',
              ),
              color: hasCaption || !visual ? bubbleColor : Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: clipsMedia ? Clip.antiAlias : Clip.none,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasCaption || !mediaIsImage)
                    media
                  else
                    Stack(
                      children: [
                        media,
                        if (!hideFooter)
                          Positioned(
                            bottom: 6,
                            right: 6,
                            left: 6,
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: bubbleColor.withValues(alpha: 0.92),
                                  shape: const StadiumBorder(),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  child: footer(),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (hasCaption)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: _buildMessageTextAndFooter(
                        context: context,
                        text: caption,
                        textColor: textColor,
                        isDeleted: false,
                        isMine: isMine,
                        scheme: scheme,
                        textTheme: textTheme,
                        hideFooter: hideFooter,
                        forceStackedFooter: true,
                        footer: footer(),
                      ),
                    )
                  else if (!mediaIsImage && !hideFooter)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: footer(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      label: isMine ? context.l10n.messageSentByMe : senderDisplayName,
      child: TouchContainer(
        borderRadius: BorderRadius.circular(radius),
        enableHaptics: false,
        onLongPress: onLongPress,
        onSecondaryTapDown: onLongPress == null ? null : (_) => onLongPress!(),
        onDoubleTap: onReactionTap == null
            ? null
            : () {
                final reaction = ref
                    .read(uiSettingsProvider)
                    .doubleTapReactionEmoji;
                if (reaction.isNotEmpty) {
                  TriSync.reaction(ref: ref, context: context);
                  onReactionTap!(reaction);
                }
              },
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: body,
        ),
      ),
    );
  }


}
