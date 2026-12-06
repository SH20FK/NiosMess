part of '../../chat_list_screen.dart';

extension _ChatListActions on _ChatListScreenState {
  String _previewText(String? raw, {bool cache = true}) {
    final String text =
        (LiveLocation.parse(raw ?? '')?.preview ??
                InteractiveMessage.parse(raw ?? '')?.preview ??
                raw ??
                '')
            .trim();
    if (text.isEmpty) return context.l10n.chatNoMessages;
    final Match? match = _ChatListScreenState._forwardedPattern.firstMatch(text);
    if (match != null) {
      return context.l10n.chatPreviewForwardedFrom(
        match.group(1) ?? context.l10n.commonUnknown,
      );
    }
    return _previewFormatter.format(text, cache: cache);
  }

  _LastMessageKind? _lastMessageKind(ApiMessage? message) {
    if (message == null || !message.hasMedia) {
      return null;
    }
    final String mediaType = (message.mediaType ?? '').toLowerCase();
    final String msgType = message.msgType.toLowerCase();
    final String fileName = (message.mediaName ?? message.mediaUrl ?? '')
        .trim();

    if (mediaType.startsWith('image/') || msgType.contains('image')) {
      return _LastMessageKind.photo;
    }
    if (mediaType.startsWith('video/') || msgType.contains('video')) {
      return _LastMessageKind.video;
    }
    if (mediaType.startsWith('audio/') ||
        msgType.contains('audio') ||
        msgType.contains('voice')) {
      return _LastMessageKind.audio;
    }

    final FileTypeInfo info = FileTypeDetector.detect(
      fileName: fileName,
      mimeType: mediaType,
    );
    return switch (info.category) {
      FileTypeCategory.image => _LastMessageKind.photo,
      FileTypeCategory.video => _LastMessageKind.video,
      FileTypeCategory.audio => _LastMessageKind.audio,
      _ => _LastMessageKind.file,
    };
  }

  String _lastMessageKindLabel(_LastMessageKind kind) {
    return switch (kind) {
      _LastMessageKind.photo => context.l10n.chatPreviewPhoto,
      _LastMessageKind.video => context.l10n.chatPreviewVideo,
      _LastMessageKind.audio => context.l10n.chatPreviewAudio,
      _LastMessageKind.file => context.l10n.chatPreviewFile,
    };
  }

  IconData? _chatPreviewIcon(ApiChatSummary chat) {
    if (chat.isSecret) return null;
    final _LastMessageKind? kind = _lastMessageKind(chat.lastMessage);
    if (kind == null) return null;
    return switch (kind) {
      _LastMessageKind.photo => Icons.photo_camera_rounded,
      _LastMessageKind.video => Icons.videocam_rounded,
      _LastMessageKind.audio => Icons.audiotrack_rounded,
      _LastMessageKind.file => Icons.attach_file_rounded,
    };
  }

  String _chatPreview(ApiChatSummary chat) {
    final message = chat.lastMessage;
    if (chat.isSecret) return context.l10n.inboxEncryptedPreview;
    if (message != null &&
        !message.isDecrypted &&
        (message.e2eeContent != null || message.isE2ee)) {
      return context.l10n.noticeNewMessage;
    }
    final ApiMessage? lastMessage = chat.lastMessage;
    final String preview = _previewText(
      lastMessage?.content,
      cache: !chat.isSecret,
    );
    final bool hasMessage = (lastMessage?.content ?? '').trim().isNotEmpty;
    final _LastMessageKind? kind = _lastMessageKind(lastMessage);
    // The icon before the preview already names the media type. The word is
    // used only when there is no caption to show.
    final String typedPreview = kind == null || hasMessage
        ? preview
        : _lastMessageKindLabel(kind);
    final String description = chat.description.trim();
    if (chat.chatType == 'channel') {
      if (lastMessage != null) {
        return typedPreview;
      }
      if (description.isNotEmpty) {
        return description;
      }
      return context.l10n.groupNoPostsYet;
    }
    if (chat.chatType == 'group') {
      if (lastMessage != null) {
        // The tile paints the author itself, see [_chatPreviewAuthor].
        return typedPreview;
      }
      if (description.isNotEmpty) {
        return description;
      }
      return context.l10n.chatNoMessages;
    }
    return typedPreview;
  }

  /// Author of the last message of a group, shown before its preview.
  String? _chatPreviewAuthor(ApiChatSummary chat) {
    final ApiMessage? message = chat.lastMessage;
    if (chat.chatType != 'group' || chat.isSecret || message == null) {
      return null;
    }
    // An undecrypted message shows a neutral notice without a name.
    if (!message.isDecrypted &&
        (message.e2eeContent != null || message.isE2ee)) {
      return null;
    }
    final String author = message.senderDisplayName.trim().isNotEmpty
        ? message.senderDisplayName.trim()
        : message.senderUsername.trim();
    return author.isEmpty ? null : author;
  }

  Color _avatarColor(int seed, ColorScheme scheme) {
    return NiosMark.resolveColor('$seed', scheme);
  }

  /// Mutes or unmutes [chat] and says which of the two happened.
  Future<void> _toggleMute(ApiChatSummary chat) async {
    final bool wasMuted = ref.read(chatMutedProvider(chat.id)).value ?? false;
    try {
      await ref.read(chatMutedProvider(chat.id).notifier).toggle();
    } catch (error) {
      if (mounted) AppToast.showError(context, error);
      return;
    }
    if (!mounted) return;
    AppToast.showInfo(
      context,
      wasMuted ? context.l10n.inboxUnmutedToast : context.l10n.inboxMutedToast,
    );
  }

  /// Pins, archives or marks [chats] unread and reports a refusal. Returns
  /// whether the server stored the change.
  Future<bool> _setInboxState(
    List<ApiChatSummary> chats, {
    bool? pinned,
    bool? archived,
    bool? unread,
  }) async {
    try {
      await ref
          .read(chatsProvider.notifier)
          .setInboxState(
            chats,
            pinned: pinned,
            archived: archived,
            unread: unread,
          );
      return true;
    } on ChatPinLimitException {
      if (mounted) {
        AppToast.showError(
          context,
          context.l10n.inboxPinLimit(kMaxPinnedChats),
        );
      }
    } catch (error) {
      if (mounted) AppToast.showError(context, error);
    }
    return false;
  }

  /// Moves [chat] to the archive or back and offers to take that back.
  Future<void> _toggleArchive(ApiChatSummary chat) async {
    final bool archive = !chat.isArchived;
    if (!await _setInboxState(<ApiChatSummary>[chat], archived: archive)) {
      return;
    }
    if (!mounted) return;
    AppToast.showAction(
      context,
      message: archive
          ? context.l10n.inboxArchivedToast
          : context.l10n.inboxUnarchivedToast,
      actionLabel: context.l10n.commonCancel,
      icon: archive ? Icons.archive_outlined : Icons.unarchive_outlined,
      onAction: () => unawaited(
        _setInboxState(
          <ApiChatSummary>[chat],
          archived: !archive,
          // Archiving took the pin off: the way back returns it.
          pinned: archive && chat.isPinned ? true : null,
        ),
      ),
    );
  }

  /// Switches the list between the inbox and the archive.
  void _toggleArchiveView() {
    if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
    _endSelection();
    _updateState(() => _archiveOpen = !_archiveOpen);
    // The two are different lists: each starts at the top.
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Widget _archiveRow(InboxRows rows, bool open, bool compact) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
    sliver: SliverToBoxAdapter(
      child: _ArchiveRow(
        key: const ValueKey<String>('inbox-archive-row'),
        count: rows.archived.length,
        unread: rows.archivedUnread,
        open: open,
        compact: compact,
        onTap: _toggleArchiveView,
      ),
    ),
  );

  /// Deletes a direct or secret conversation, or leaves a group or channel.
  /// No confirmation and no list refresh: the callers own both.
  Future<void> _removeChat(ApiChatSummary chat) async {
    final int? userId = ref.read(authProvider).session?.userId;
    if (chat.isSecret && !chat.keyMismatch) {
      final secret = await ref.read(secretChatCoordinatorProvider.future);
      if (secret == null) throw StateError('Secret account unavailable');
      await secret.deleteConversation(chat.id);
    } else {
      await ref.read(chatRepositoryProvider).leaveChat(chat.id);
    }
    // Only after the server accepted the removal: the coordinator owns the
    // secret journal, the two caches below are still keyed by the chat.
    // The erasure is best effort and runs behind the UI: a store that is slow
    // to open must not fail the leave nor hold back the next chat of a bulk
    // delete. It still starts here, right after the server answered.
    unawaited(purgeChatLocalCache(chat.id, userId: userId));
  }

  Future<void> _leaveChat(BuildContext context, ApiChatSummary chat) async {
    final bool isDirect =
        chat.chatType != 'group' && chat.chatType != 'channel';
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      title: isDirect
          ? context.l10n.inboxDeleteNamed(chat.name)
          : context.l10n.inboxLeaveNamed(chat.name),
      subtitle: chat.isSecret
          ? context.l10n.secretDeleteWarning
          : isDirect
          ? context.l10n.modalDeleteChatBody
          : context.l10n.groupManageLeaveBody,
      confirmLabel: isDirect
          ? context.l10n.commonDelete
          : context.l10n.groupManageLeave,
      cancelLabel: context.l10n.commonCancel,
      icon: isDirect ? Icons.delete_outline_rounded : Icons.logout_rounded,
      destructive: true,
    );
    if (confirmed != true) return;

    try {
      await _removeChat(chat);
      await ref.read(chatsProvider.notifier).refresh();
      if (!context.mounted) return;
      AppToast.showSuccess(
        context,
        isDirect ? context.l10n.inboxDeleted : context.l10n.chatListLeft,
      );
    } catch (e) {
      if (!context.mounted) return;
      AppToast.showError(context, e);
    }
  }

  /// Opens the actions of [chat]: a menu at the pointer for a right click
  /// ([anchor] is its global position), the action sheet for a long press.
  Future<void> _showChatContextMenu(
    BuildContext context,
    ApiChatSummary chat, {
    Offset? anchor,
  }) async {
    if (anchor != null && _openCursorMenu(chat, anchor)) return;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isMuted = ref.read(chatMutedProvider(chat.id)).value ?? false;
    final ChatActionResult? action = await ChatActionsModal.show(
      context,
      chat: chat,
      avatarColor: _avatarColor(chat.id, scheme),
      isMuted: isMuted,
    );

    if (action == null || !context.mounted) return;
    await _runChatAction(chat, action);
  }

  /// Runs one action of the sheet or of the cursor menu on [chat].
  Future<void> _runChatAction(
    ApiChatSummary chat,
    ChatActionResult action,
  ) async {
    if (!mounted) return;
    switch (action) {
      case ChatActionResult.preview:
        await _peekChat(context, chat);
        return;
      case ChatActionResult.markRead:
        await _markRead(chat);
        return;
      case ChatActionResult.markUnread:
        await _setInboxState(<ApiChatSummary>[chat], unread: true);
        return;
      case ChatActionResult.togglePin:
        await _setInboxState(<ApiChatSummary>[chat], pinned: !chat.isPinned);
        return;
      case ChatActionResult.toggleMute:
        await _toggleMute(chat);
        return;
      case ChatActionResult.toggleArchive:
        await _toggleArchive(chat);
        return;
      case ChatActionResult.addToFolder:
        await _addToFolder(context, chat);
        return;
      case ChatActionResult.select:
        _togglePick(chat.id);
        return;
      case ChatActionResult.leave:
        await _leaveChat(context, chat);
        return;
    }
  }

  /// Opens Peek & Pop preview for [chat] using locally cached messages without
  /// sending any read receipt.
  Future<void> _peekChat(BuildContext context, ApiChatSummary chat) async {
    final int? currentUserId = ref.read(authProvider).session?.userId;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isMuted = ref.read(chatMutedProvider(chat.id)).value ?? false;
    List<ApiMessage> cached = const <ApiMessage>[];
    if (!chat.isSecret) {
      try {
        cached = await EncryptedMessageCache.loadMessages(
          chat.id,
          userId: currentUserId,
        );
      } catch (_) {}
    }
    if (!context.mounted) return;
    await ChatPeekPreviewDialog.show(
      context,
      chat: chat,
      avatarColor: _avatarColor(chat.id, scheme),
      messages: cached,
      currentUserId: currentUserId,
      isMuted: isMuted,
      onOpenChat: () {
        if (context.mounted) context.push('/chat/${chat.id}');
      },
      onMarkRead: () => unawaited(_markRead(chat)),
      onToggleMute: () => unawaited(_toggleMute(chat)),
    );
  }

  /// Adds [chat] to a folder's own list, or takes it out of it.
  Future<void> _addToFolder(BuildContext context, ApiChatSummary chat) async {
    final List<ChatFolder> folders =
        ref.read(chatFoldersProvider).value ?? const <ChatFolder>[];
    if (folders.isEmpty) {
      // Nothing to add to yet: folder management creates the first one.
      await openChatFolders(context);
      return;
    }
    final ChatFolder? folder = await ChatActionsModal.pickFolder(
      context,
      chat: chat,
      folders: folders,
    );
    if (folder == null || !context.mounted) return;

    final bool remove = folder.chatIds.contains(chat.id);
    final List<int> chatIds = remove
        ? folder.chatIds.where((int id) => id != chat.id).toList()
        : <int>[...folder.chatIds, chat.id];
    if (chatIds.isEmpty && folder.types.isEmpty) {
      // A folder cannot be left without a single rule: taking out its last
      // chat is a decision about the folder itself.
      await openChatFolders(context);
      return;
    }
    try {
      await ref
          .read(chatFoldersProvider.notifier)
          .save(
            ChatFolder(
              id: folder.id,
              title: folder.title,
              chatIds: chatIds,
              types: folder.types,
              unreadOnly: folder.unreadOnly,
              position: folder.position,
              version: folder.version,
            ),
          );
    } on ChatFolderVersionConflict {
      if (context.mounted) {
        AppToast.showError(context, context.l10n.inboxFolderConflict);
      }
      return;
    } catch (error) {
      if (context.mounted) AppToast.showError(context, error);
      return;
    }
    if (!context.mounted) return;
    AppToast.showSuccess(
      context,
      remove
          ? context.l10n.inboxFolderRemoved(folder.title)
          : context.l10n.inboxFolderAdded(folder.title),
    );
  }

  /// Picks or unpicks [chatId]. The first pick enters multi-select, unpicking
  /// the last chat leaves it.
  void _togglePick(int chatId) {
    ref.read(inboxSelectionProvider.notifier).toggle(chatId);
  }

  void _endSelection() => ref.read(inboxSelectionProvider.notifier).clear();

  /// Picked chats that are still in the list.
  List<ApiChatSummary> _selectedChats() {
    final Set<int> ids = ref.read(inboxSelectionProvider);
    final List<ApiChatSummary> chats =
        ref.read(visibleChatsProvider).value ?? const <ApiChatSummary>[];
    return chats
        .where((ApiChatSummary chat) => ids.contains(chat.id))
        .toList(growable: false);
  }

  Future<void> _markSelectedRead() async {
    final List<ApiChatSummary> unread = _selectedChats()
        .where((ApiChatSummary chat) => chat.hasUnread)
        .toList(growable: false);
    _endSelection();
    // Each chat reports its own failure, with a retry.
    await Future.wait(unread.map(_markRead));
  }

  /// Mutes every picked chat; when all of them are muted already, unmutes.
  Future<void> _toggleSelectedMute() async {
    final List<int> ids = _selectedChats()
        .where((ApiChatSummary chat) => !chat.isSaved)
        .map((ApiChatSummary chat) => chat.id)
        .toList(growable: false);
    _endSelection();
    if (ids.isEmpty) return;
    try {
      final Set<int> muted = await ref.read(chatMuteHubProvider.future);
      final bool mute = !ids.every(muted.contains);
      await ref.read(chatMuteHubProvider.notifier).setMutedAll(ids, mute);
      if (!mounted) return;
      AppToast.showInfo(
        context,
        mute ? context.l10n.inboxMutedToast : context.l10n.inboxUnmutedToast,
      );
    } catch (error) {
      if (mounted) AppToast.showError(context, error);
    }
  }

  /// Deletes the picked direct chats and leaves the picked groups and
  /// channels, after one confirmation for all of them.
  Future<void> _deleteSelected() async {
    final List<ApiChatSummary> chats = _selectedChats();
    if (chats.isEmpty) {
      _endSelection();
      return;
    }
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      title: context.l10n.inboxDeleteSelectedTitle(chats.length),
      subtitle: context.l10n.inboxDeleteSelectedBody,
      confirmLabel: context.l10n.commonDelete,
      cancelLabel: context.l10n.commonCancel,
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    _endSelection();

    int removed = 0;
    Object? failure;
    for (final ApiChatSummary chat in chats) {
      try {
        await _removeChat(chat);
        removed++;
      } catch (error) {
        // One chat that refuses does not stop the rest.
        failure ??= error;
      }
    }
    await ref.read(chatsProvider.notifier).refresh();
    if (!mounted) return;
    final Object? error = failure;
    if (error != null) AppToast.showError(context, error);
    if (removed > 0) {
      AppToast.showSuccess(context, context.l10n.inboxDeletedCount(removed));
    }
  }

}
