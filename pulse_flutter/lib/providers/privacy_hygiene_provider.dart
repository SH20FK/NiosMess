import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulse_flutter/models/sanitized_attachment_report.dart';

const String kSenderLinkPreviewPrefKey = 'privacy.senderLinkPreviewEnabled';

@immutable
class PrivacyHygieneState {
  const PrivacyHygieneState({
    this.reportsById = const <String, SanitizedAttachmentReport>{},
    this.senderLinkPreviewEnabled = false,
  });

  /// O(1) cache of attachment metadata reports keyed by local `attachmentId`.
  final Map<String, SanitizedAttachmentReport> reportsById;

  /// Single opt-in privacy toggle (disabled by default per `audit_14.md`).
  final bool senderLinkPreviewEnabled;

  SanitizedAttachmentReport? reportFor(String attachmentId) =>
      reportsById[attachmentId];

  PrivacyHygieneState copyWith({
    Map<String, SanitizedAttachmentReport>? reportsById,
    bool? senderLinkPreviewEnabled,
  }) {
    return PrivacyHygieneState(
      reportsById: reportsById ?? this.reportsById,
      senderLinkPreviewEnabled:
          senderLinkPreviewEnabled ?? this.senderLinkPreviewEnabled,
    );
  }
}

class PrivacyHygieneNotifier extends Notifier<PrivacyHygieneState> {
  @override
  PrivacyHygieneState build() {
    _loadPref();
    return const PrivacyHygieneState();
  }

  Future<void> _loadPref() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool enabled = prefs.getBool(kSenderLinkPreviewPrefKey) ?? false;
      if (state.senderLinkPreviewEnabled != enabled) {
        state = state.copyWith(senderLinkPreviewEnabled: enabled);
      }
    } catch (_) {}
  }

  void putReport(String attachmentId, SanitizedAttachmentReport report) {
    final Map<String, SanitizedAttachmentReport> next =
        Map<String, SanitizedAttachmentReport>.of(state.reportsById);
    next[attachmentId] = report;
    state = state.copyWith(reportsById: next);
  }

  void removeReport(String attachmentId) {
    if (!state.reportsById.containsKey(attachmentId)) return;
    final Map<String, SanitizedAttachmentReport> next =
        Map<String, SanitizedAttachmentReport>.of(state.reportsById)
          ..remove(attachmentId);
    state = state.copyWith(reportsById: next);
  }

  void toggleKeepOriginal(String attachmentId) {
    final SanitizedAttachmentReport? existing = state.reportsById[attachmentId];
    if (existing == null || existing.isSignedPdf) return;
    putReport(
      attachmentId,
      existing.copyWith(keepOriginal: !existing.keepOriginal),
    );
  }

  Future<void> setSenderLinkPreviewEnabled(bool enabled) async {
    state = state.copyWith(senderLinkPreviewEnabled: enabled);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kSenderLinkPreviewPrefKey, enabled);
    } catch (_) {}
  }
}

final NotifierProvider<PrivacyHygieneNotifier, PrivacyHygieneState>
    privacyHygieneProvider =
    NotifierProvider<PrivacyHygieneNotifier, PrivacyHygieneState>(
  PrivacyHygieneNotifier.new,
);
