import 'package:flutter/foundation.dart';

/// Features that need a live camera feed.
///
/// The `camera` plugin has no macOS/Windows/Linux implementation, so the UI
/// must hide capture affordances on desktop and let users attach media from
/// disk instead of failing with a MissingPluginException.
bool get isCameraCaptureSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Features that need runtime permission prompts from permission_handler.
///
/// permission_handler supports Android, iOS and Windows only. On macOS (and
/// Linux) the system prompts for camera/microphone/notifications by itself
/// when the feature is first used, so asking through the plugin would throw.
bool get usesRuntimePermissionPlugin =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.windows);
