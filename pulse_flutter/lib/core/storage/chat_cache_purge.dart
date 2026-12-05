import 'package:flutter/foundation.dart';
import 'package:pulse_flutter/core/storage/chat_media_cache.dart';
import 'package:pulse_flutter/core/storage/encrypted_message_cache.dart';
import 'package:pulse_flutter/core/utils/draft_storage.dart';

/// Erasures handed to the storage layer that have not settled yet.
final Set<Future<void>> _inFlight = <Future<void>>{};

/// Erases the local copies of a chat this account has just left or deleted.
///
/// Call it only after the server confirmed the leave/delete. A request that
/// failed keeps the cached history: the user can still open the chat, and the
/// cache must not disappear under them.
///
/// Local erasure is deliberately best effort. The chat is already gone on the
/// server, so a storage failure (a box that is not open, a locked file, a
/// plugin that stops answering) is logged here instead of turning a completed
/// leave into an error for the user.
///
/// The returned future settles when this one chat is erased, and it never
/// completes with an error. A caller that removes several chats should still
/// not await it per chat: the message and media stores open lazily, and one
/// store that answers slowly must not stop the bulk loop from reaching the
/// next chat. [flushChatCachePurges] waits for the whole queue instead.
Future<void> purgeChatLocalCache(int chatId, {int? userId}) {
  final Future<void> job = _eraseChat(chatId, userId: userId);
  _inFlight.add(job);
  job.whenComplete(() => _inFlight.remove(job));
  return job;
}

/// Completes once every erasure started so far has settled.
///
/// The purge runs behind the UI, so nothing on screen waits for it. A caller
/// that needs the storage to be clean — a test, or a wipe that follows a
/// logout — awaits this a single time instead of tightening the leave path.
@visibleForTesting
Future<void> flushChatCachePurges() async {
  while (_inFlight.isNotEmpty) {
    final List<Future<void>> jobs = _inFlight.toList(growable: false);
    await Future.wait(jobs);
    _inFlight.removeAll(jobs);
  }
}

/// One chat's local rows, the readable message window first.
///
/// Both steps tolerate a store that was never opened: the caches clear what
/// they can see and log the rest, so a failure here can never bubble up to the
/// leave that already succeeded.
Future<void> _eraseChat(int chatId, {int? userId}) async {
  try {
    await EncryptedMessageCache.purgeChat(chatId, userId: userId);
    await ChatMediaCache.clearChatMedia(chatId);
    if (userId != null) {
      await DraftStorage.forAccount(userId).remove(chatId);
    }
  } catch (e) {
    debugPrint('[ChatCache] purge failed for chat $chatId: $e');
  }
}
