import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_service.dart';
import 'package:pulse_flutter/core/utils/e2ee_file_crypto.dart';
import 'package:pulse_flutter/services/privacy_hygiene_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:universal_io/io.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/utils/cancellation_token.dart';
import 'package:pulse_flutter/models/api/upload_models.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/connectivity_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';

export 'package:pulse_flutter/models/api/upload_models.dart'
    show UploadStage, UploadMetrics, UploadSpeedTracker;

class UploadTask {
  const UploadTask({
    required this.localId,
    required this.chatId,
    required this.filePath,
    this.bytes,
    required this.filename,
    required this.mediaSubtype,
    required this.fileSize,
    required this.progress,
    this.bytesSent = 0,
    required this.status,
    this.stage = UploadStage.queued,
    this.metrics = const UploadMetrics(),
    this.text = '',
    this.replyToId,
    this.e2eeFileKey,
    this.error,
  });

  final String localId;
  final int chatId;
  final String filePath;
  final Uint8List? bytes;
  final String filename;
  final String mediaSubtype;
  final int fileSize;
  final double progress;
  final int bytesSent;
  final UploadStatus status;
  final UploadStage stage;
  final UploadMetrics metrics;
  final String text;
  final int? replyToId;

  /// Per-file AES key for secret chats (bytes are already encrypted).
  final Uint8List? e2eeFileKey;
  final String? error;

  UploadTask copyWith({
    double? progress,
    int? bytesSent,
    UploadStatus? status,
    UploadStage? stage,
    UploadMetrics? metrics,
    String? error,
    bool clearError = false,
    Uint8List? e2eeFileKey,
  }) {
    return UploadTask(
      localId: localId,
      chatId: chatId,
      filePath: filePath,
      bytes: bytes,
      filename: filename,
      mediaSubtype: mediaSubtype,
      fileSize: fileSize,
      progress: progress ?? this.progress,
      bytesSent: bytesSent ?? this.bytesSent,
      status: status ?? this.status,
      stage: stage ?? this.stage,
      metrics: metrics ?? this.metrics,
      text: text,
      replyToId: replyToId,
      e2eeFileKey: e2eeFileKey ?? this.e2eeFileKey,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

enum UploadStatus { pending, uploading, success, error }

class UploadQueueNotifier extends Notifier<Map<String, UploadTask>> {
  static const int _maxConcurrentUploads = 3;

  final Map<String, CancellationToken> _cancellationTokens =
      <String, CancellationToken>{};
  final Map<String, UploadSpeedTracker> _speedTrackers =
      <String, UploadSpeedTracker>{};
  final Map<String, DateTime> _lastUiUpdates = <String, DateTime>{};
  final Map<String, double> _lastReportedProgress = <String, double>{};
  final Map<String, ValueNotifier<double>> _progressNotifiers =
      <String, ValueNotifier<double>>{};
  static const Duration _uiProgressInterval = Duration(milliseconds: 80);

  /// Leaf 120 Hz progress ticker for a single upload. Updates without cloning
  /// the Riverpod state map or rebuilding the enclosing `MessageBubble`.
  ValueListenable<double> progressListenable(String localId) =>
      _progressNotifiers.putIfAbsent(
        localId,
        () => ValueNotifier<double>(state[localId]?.progress ?? 0.0),
      );

  void _emitProgress(String localId, double progress) {
    _progressNotifiers
        .putIfAbsent(localId, () => ValueNotifier<double>(progress))
        .value = progress;
  }

  void _disposeProgressNotifier(String localId) {
    final ValueNotifier<double>? n = _progressNotifiers.remove(localId);
    n?.dispose();
  }

  @override
  Map<String, UploadTask> build() {
    ref.onDispose(() {
      for (final ValueNotifier<double> n in _progressNotifiers.values) {
        n.dispose();
      }
      _progressNotifiers.clear();
    });
    // Crash recovery: encrypted staging files from a previous process must
    // not pile up in the temp directory.
    unawaited(_sweepStaleEncryptions());
    ref.listen(connectivityProvider, (
      AsyncValue<bool>? prev,
      AsyncValue<bool> next,
    ) {
      final prevConnected = prev?.asData?.value ?? false;
      final nextConnected = next.asData?.value ?? false;
      if (!prevConnected && nextConnected) {
        retryAllErrors();
      }
    });
    return const <String, UploadTask>{};
  }

  Future<void> _sweepStaleEncryptions() async {
    try {
      final Directory dir = await getTemporaryDirectory();
      final DateTime cutoff = DateTime.now().subtract(
        const Duration(hours: 1),
      );
      await for (final FileSystemEntity entity in dir.list()) {
        if (entity is! File) continue;
        final String name = entity.path.split(RegExp(r'[/\\]')).last;
        if (!name.startsWith('nios-e2e-') || !name.endsWith('.bin')) continue;
        try {
          final FileStat stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) await entity.delete();
        } catch (_) {}
      }
    } catch (_) {
      // Temp-directory access is best effort; uploads still work without it.
    }
  }

  void enqueue({
    required String localId,
    required int chatId,
    required String filePath,
    Uint8List? bytes,
    required String filename,
    required String mediaSubtype,
    required int fileSize,
    String text = '',
    int? replyToId,
    Uint8List? e2eeFileKey,
  }) {
    final task = UploadTask(
      localId: localId,
      chatId: chatId,
      filePath: filePath,
      bytes: bytes,
      filename: filename,
      mediaSubtype: mediaSubtype,
      fileSize: fileSize,
      progress: 0.0,
      status: UploadStatus.pending,
      stage: UploadStage.queued,
      metrics: UploadMetrics(totalBytes: fileSize),
      text: text,
      replyToId: replyToId,
      e2eeFileKey: e2eeFileKey,
    );

    state = {...state, localId: task};
    _pump();
  }

  /// Starts pending tasks while staying under the concurrency limit.
  void _pump() {
    final int active = state.values
        .where(
          (UploadTask t) =>
              t.status == UploadStatus.uploading ||
              t.stage == UploadStage.uploading ||
              t.stage == UploadStage.processing ||
              t.stage == UploadStage.sendingMessage,
        )
        .length;
    final List<String> pending = state.entries
        .where(
          (MapEntry<String, UploadTask> e) =>
              e.value.status == UploadStatus.pending ||
              e.value.stage == UploadStage.queued,
        )
        .map((MapEntry<String, UploadTask> e) => e.key)
        .toList();
    for (int i = active; i < _maxConcurrentUploads && pending.isNotEmpty; i++) {
      _startUpload(pending.removeAt(0));
    }
  }

  Future<void> _startUpload(String localId) async {
    final task = state[localId];
    if (task == null ||
        task.status == UploadStatus.uploading ||
        task.stage == UploadStage.uploading) {
      return;
    }

    final CancellationToken cancelToken = CancellationToken();
    _cancellationTokens[localId] = cancelToken;
    final UploadSpeedTracker speedTracker = UploadSpeedTracker();
    _speedTrackers[localId] = speedTracker;

    state = {
      ...state,
      localId: task.copyWith(
        status: UploadStatus.uploading,
        stage: UploadStage.uploading,
        progress: 0.0,
        bytesSent: 0,
        clearError: true,
      ),
    };

    String? encryptedTemporaryPath;
    Uint8List? ordinaryFileKey;
    try {
      var wirePath = task.filePath.isNotEmpty ? task.filePath : null;
      var wireBytes = task.bytes;
      var wireSize = task.fileSize;
      // Feature #14: Lossless Privacy Hygiene before E2EE encryption/upload.
      if (wireBytes != null && wireBytes.isNotEmpty) {
        final String kind = PrivacyHygieneService.detectMediaKind(wireBytes);
        if (kind == 'jpeg' || kind == 'png' || kind == 'webp' || kind == 'pdf') {
          final SanitizedBytesOutcome cleaned =
              await PrivacyHygieneService.stripBytes(wireBytes);
          wireBytes = cleaned.bytes;
          wireSize = wireBytes.length;
        }
      }
      final ordinary = ref.read(ordinaryE2eeProvider);
      final chat = ref.read(chatByIdProvider(task.chatId));
      final bool encryptLocally =
          task.e2eeFileKey == null &&
          chat?.isSecret != true &&
          ordinary != null &&
          await ordinary.prepare(task.chatId) != null;
      if (encryptLocally) {
        ordinaryFileKey = E2eeFileCrypto.generateFileKey();
        if (wireBytes != null && wireBytes.isNotEmpty) {
          state = {
            ...state,
            localId: (state[localId] ?? task).copyWith(
              progress: 0.05,
              stage: UploadStage.uploading,
            ),
          };
          wireBytes = await E2eeFileCrypto.encrypt(wireBytes, ordinaryFileKey);
          wirePath = null;
          wireSize = wireBytes.length;
        } else {
          final temp = await getTemporaryDirectory();
          encryptedTemporaryPath =
              '${temp.path}/nios-e2e-${const Uuid().v4()}.bin';
          await E2eeFileCrypto.encryptFile(
            plainPath: wirePath!,
            outputPath: encryptedTemporaryPath,
            key: ordinaryFileKey,
            onProgress: (processed, total) {
              if (cancelToken.isCancelled) return;
              final currentTask = state[localId];
              if (currentTask == null) return;
              final double frac = total > 0
                  ? (processed / total).clamp(0.0, 1.0)
                  : 1.0;
              final double encProgress = (0.01 + frac * 0.17).clamp(0.01, 0.18);
              final DateTime now = DateTime.now();
              final DateTime? lastUpdate = _lastUiUpdates[localId];
              if (lastUpdate == null ||
                  now.difference(lastUpdate) >= _uiProgressInterval ||
                  frac >= 1.0) {
                _lastUiUpdates[localId] = now;
                _lastReportedProgress[localId] = encProgress;
                _emitProgress(localId, encProgress);
                if (frac >= 1.0 || currentTask.stage != UploadStage.uploading) {
                  state = {
                    ...state,
                    localId: currentTask.copyWith(
                      progress: encProgress,
                      bytesSent: (task.fileSize * encProgress).round(),
                      stage: UploadStage.uploading,
                    ),
                  };
                }
              }
            },
          );
          wirePath = encryptedTemporaryPath;
          wireSize = await File(wirePath).length();
        }
      }
      final double uploadBase = encryptLocally ? 0.18 : 0.0;
      final double uploadSpan = 0.99 - uploadBase;
      final uploadId = await ref
          .read(chatRepositoryProvider)
          .uploadStreamInChunks(
            filePath: wirePath,
            bytes: wireBytes,
            filename: task.filename,
            mediaSubtype: task.mediaSubtype,
            fileSize: wireSize,
            cancellationToken: cancelToken,
            localId: localId,
            onProgress: (sent, total) {
              final currentTask = state[localId];
              if (currentTask != null && total > 0) {
                final metrics = speedTracker.updateProgress(sent, total);
                // Map network transfer cleanly after local encryption so the bar
                // starts moving right away instead of sitting at 0%.
                final double rawProgress = (sent / total).clamp(0.0, 1.0);
                final double cappedProgress =
                    (uploadBase + rawProgress * uploadSpan).clamp(
                      uploadBase,
                      0.99,
                    );

                final DateTime now = DateTime.now();
                final DateTime? lastUpdate = _lastUiUpdates[localId];
                final double lastProgress =
                    _lastReportedProgress[localId] ?? 0.0;
                final double progressDelta = (cappedProgress - lastProgress)
                    .abs();

                final bool shouldPublish =
                    lastUpdate == null ||
                    now.difference(lastUpdate) >= _uiProgressInterval ||
                    progressDelta >= 0.01 ||
                    cappedProgress >= 0.99;

                if (shouldPublish) {
                  _lastUiUpdates[localId] = now;
                  _lastReportedProgress[localId] = cappedProgress;
                  _emitProgress(localId, cappedProgress);
                  // Keep Riverpod map churn off intermediate 80 ms progress ticks;
                  // emit state changes on stage transitions and completion threshold.
                  if (cappedProgress >= 0.99 ||
                      currentTask.stage != UploadStage.uploading) {
                    state = {
                      ...state,
                      localId: currentTask.copyWith(
                        progress: cappedProgress,
                        bytesSent: sent,
                        stage: UploadStage.uploading,
                        metrics: metrics,
                      ),
                    };
                  }
                }
              }
            },
            onStageChanged: (UploadStage stage) {
              _lastUiUpdates[localId] = DateTime.now();
              final currentTask = state[localId];
              if (currentTask != null) {
                state = {
                  ...state,
                  localId: currentTask.copyWith(
                    stage: stage,
                    progress: stage == UploadStage.processing
                        ? 0.99
                        : currentTask.progress,
                  ),
                };
              }
            },
          );

      if (cancelToken.isCancelled) {
        _cancellationTokens.remove(localId);
        _speedTrackers.remove(localId);
        _lastUiUpdates.remove(localId);
        _lastReportedProgress.remove(localId);
        return;
      }

      final currentTask = state[localId];
      if (currentTask != null) {
        state = {
          ...state,
          localId: currentTask.copyWith(
            stage: UploadStage.sendingMessage,
            progress: 0.99,
          ),
        };

        String? e2eePlaintext;
        final effectiveKey = ordinaryFileKey ?? task.e2eeFileKey;
        if (effectiveKey != null) {
          final String keyB64 = base64Encode(effectiveKey);
          e2eePlaintext = jsonEncode(<String, dynamic>{
            'type': 'nios_file_key',
            'keyB64': keyB64,
            'e2ee_file': true,
            'fk': keyB64,
            'name': task.filename,
            'size': task.fileSize,
          });
        }
        await ref
            .read(chatMessagesProvider(task.chatId).notifier)
            .send(
              task.text,
              replyToId: task.replyToId,
              uploadId: uploadId,
              msgType: task.mediaSubtype == 'voice'
                  ? 'voice'
                  : (task.mediaSubtype == 'circle' ? 'circle' : 'media'),
              localId: localId,
              e2eePlaintext: e2eePlaintext,
              e2eeFileKey: effectiveKey != null
                  ? base64Encode(effectiveKey)
                  : null,
            );

        _cancellationTokens.remove(localId);
        _speedTrackers.remove(localId);
        _lastUiUpdates.remove(localId);
        _lastReportedProgress.remove(localId);

        unawaited(
          ref.read(appSoundProvider).playEvent(SoundEvent.uploadComplete),
        );
        state = {...state}..remove(localId);
        _pump();
      }
    } catch (e, st) {
      _cancellationTokens.remove(localId);
      _speedTrackers.remove(localId);
      _lastUiUpdates.remove(localId);
      _lastReportedProgress.remove(localId);

      if (cancelToken.isCancelled || e is UploadCancelledException) {
        debugPrint('[UploadQueue] Upload cancelled for $localId');
        state = {...state}..remove(localId);
        _pump();
        return;
      }

      debugPrint('[UploadQueue] Upload failed for $localId: $e\n$st');
      unawaited(ref.read(appSoundProvider).playEvent(SoundEvent.uploadError));
      final currentTask = state[localId];
      if (currentTask != null) {
        state = {
          ...state,
          localId: currentTask.copyWith(
            status: UploadStatus.error,
            stage: UploadStage.failed,
            error: e.toString(),
          ),
        };
        ref
            .read(chatMessagesProvider(task.chatId).notifier)
            .markLocalMessageFailed(localId);
        _pump();
      }
    } finally {
      if (encryptedTemporaryPath != null) {
        final encrypted = File(encryptedTemporaryPath);
        if (await encrypted.exists()) await encrypted.delete();
      }
    }
  }

  void retry(String localId) {
    final task = state[localId];
    if (task == null ||
        task.status == UploadStatus.uploading ||
        task.stage == UploadStage.uploading) {
      return;
    }
    state = {
      ...state,
      localId: task.copyWith(
        status: UploadStatus.pending,
        stage: UploadStage.queued,
        progress: 0.0,
        bytesSent: 0,
        clearError: true,
      ),
    };
    final int tempId = int.tryParse(localId) ?? 0;
    if (tempId != 0) {
      ref
          .read(chatMessagesProvider(task.chatId).notifier)
          .markLocalMessageSending(tempId);
    }
    _pump();
  }

  void cancel(String localId) {
    final task = state[localId];
    if (task == null) return;
    _cancellationTokens[localId]?.cancel();
    _cancellationTokens.remove(localId);
    _speedTrackers.remove(localId);
    _lastUiUpdates.remove(localId);
    _lastReportedProgress.remove(localId);
    _disposeProgressNotifier(localId);
    state = {...state}..remove(localId);
    final int tempId = int.tryParse(localId) ?? 0;
    ref
        .read(chatMessagesProvider(task.chatId).notifier)
        .removeOptimisticMessage(tempId);
    _pump();
  }

  void retryAllErrors() {
    for (final MapEntry<String, UploadTask> entry in state.entries) {
      if (entry.value.status == UploadStatus.error ||
          entry.value.stage == UploadStage.failed) {
        state = {
          ...state,
          entry.key: entry.value.copyWith(
            status: UploadStatus.pending,
            stage: UploadStage.queued,
            progress: 0.0,
            bytesSent: 0,
            clearError: true,
          ),
        };
        final int tempId = int.tryParse(entry.key) ?? 0;
        if (tempId != 0) {
          ref
              .read(chatMessagesProvider(entry.value.chatId).notifier)
              .markLocalMessageSending(tempId);
        }
      }
    }
    _pump();
  }
}

final uploadQueueProvider =
    NotifierProvider<UploadQueueNotifier, Map<String, UploadTask>>(
      UploadQueueNotifier.new,
    );

final uploadTaskProvider = Provider.family<UploadTask?, String>((ref, localId) {
  return ref.watch(uploadQueueProvider.select((queue) => queue[localId]));
});

/// Topology key representing currently pending/queued uploads in FIFO order.
/// String value changes ONLY when tasks enter or exit pending/queued state.
/// Riverpod will NOT notify subscribers on intermediate progress updates!
final uploadQueueTopologyKeyProvider = Provider<String>((ref) {
  String lastKey = '';
  int lastQueuedCount = 0;
  return ref.watch(
    uploadQueueProvider.select((queue) {
      int queuedCount = 0;
      for (final UploadTask t in queue.values) {
        if (t.status == UploadStatus.pending || t.stage == UploadStage.queued) {
          queuedCount++;
        }
      }
      if (queuedCount == 0 && lastQueuedCount == 0) return '';
      final StringBuffer buffer = StringBuffer();
      for (final MapEntry<String, UploadTask> entry in queue.entries) {
        if (entry.value.status == UploadStatus.pending ||
            entry.value.stage == UploadStage.queued) {
          buffer.write(entry.key);
          buffer.write(',');
        }
      }
      lastQueuedCount = queuedCount;
      final String next = buffer.toString();
      if (next == lastKey) return lastKey;
      lastKey = next;
      return next;
    }),
  );
});

/// 1-based position in queue for pending uploads. Returns 0 if active or not in queue.
final uploadQueuePositionProvider = Provider.family<int, String>((
  ref,
  localId,
) {
  final String topologyKey = ref.watch(uploadQueueTopologyKeyProvider);
  if (topologyKey.isEmpty) return 0;
  final List<String> keys = topologyKey.split(',');
  final int index = keys.indexOf(localId);
  return index >= 0 ? index + 1 : 0;
});

/// Whether the chat has any pending or transferring upload tasks.
/// Returns a primitive bool so consumers (like Composer) don't rebuild on progress updates!
final hasActiveChatUploadsProvider = Provider.family<bool, int>((ref, chatId) {
  return ref.watch(
    uploadQueueProvider.select((queue) {
      return queue.values.any(
        (UploadTask t) => t.chatId == chatId && !_isTerminal(t),
      );
    }),
  );
});

/// Tasks of one chat that are still pending or transferring.
/// Cached by task reference identity and returned unmodifiable so unrelated
/// chats do not rebuild on 80 ms progress ticks.
final activeChatUploadsProvider = Provider.family<List<UploadTask>, int>((
  ref,
  chatId,
) {
  List<UploadTask> prev = const <UploadTask>[];
  return ref.watch(
    uploadQueueProvider.select((queue) {
      final List<UploadTask> next = <UploadTask>[
        for (final UploadTask t in queue.values)
          if (t.chatId == chatId && !_isTerminal(t)) t,
      ];
      if (next.length == prev.length && _sameTaskRefs(prev, next)) {
        return prev;
      }
      prev = next.isEmpty
          ? const <UploadTask>[]
          : List<UploadTask>.unmodifiable(next);
      return prev;
    }),
  );
});

bool _sameTaskRefs(List<UploadTask> a, List<UploadTask> b) {
  for (int i = 0; i < a.length; i++) {
    if (!identical(a[i], b[i])) return false;
  }
  return true;
}

/// Finished transfers are pruned so the state map does not grow forever.
bool _isTerminal(UploadTask task) =>
    task.status == UploadStatus.success ||
    task.status == UploadStatus.error ||
    task.stage == UploadStage.completed ||
    task.stage == UploadStage.failed ||
    task.stage == UploadStage.cancelled;
