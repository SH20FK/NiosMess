import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One screen's claim on the platform screen-protection bit.
///
/// Identity *is* the contract. The constructor is deliberately not `const` —
/// a const constructor would canonicalise two `const ScreenSecurityOwner()`
/// values into the same object and silently merge two screens into one claim —
/// and `==` is not overridden.
final class ScreenSecurityOwner {
  ScreenSecurityOwner();
}

/// Ref-counted owner of the Android `FLAG_SECURE` bit.
///
/// The platform API is a single boolean on one window, but more than one screen
/// can need it at the same time: a secret chat opened on top of another secret
/// chat, a route replaced mid-navigation, a `dispose` that runs after the next
/// screen already attached. A raw `true`/`false` pair cannot tell those apart,
/// so the first `dispose` used to drop protection for the screen still visible
/// (N-24).
///
/// Every screen acquires with its own [ScreenSecurityOwner] token; the bit is
/// raised when the first token arrives and lowered only when the last one
/// releases. Calls are idempotent per token, so the duplicate enter/exit pair a
/// screen and its lifecycle may both issue never reaches the platform twice.
///
/// Platform updates are serialised: the newest state always wins, even when an
/// acquire and a release land in the same frame. A missing handler (iOS,
/// desktop, web) is swallowed exactly as before — no fallback, no UI claim.
class ScreenSecurityService {
  ScreenSecurityService._();

  static const MethodChannel _channel = MethodChannel(
    'com.niosmess.pulse/security',
  );

  static final Set<ScreenSecurityOwner> _owners = <ScreenSecurityOwner>{};
  static bool _applied = false;
  static Future<void> _queue = Future<void>.value();

  /// Whether at least one screen currently holds the bit.
  static bool get isSecure => _owners.isNotEmpty;

  /// How many screens hold the bit. Diagnostics and tests only.
  @visibleForTesting
  static int get ownerCount => _owners.length;

  /// Settles once every queued platform update has run. Tests await this
  /// instead of guessing how many microtasks a channel reply needs.
  @visibleForTesting
  static Future<void> get settled => _queue;

  /// Raises the bit for [owner]. A second acquire from the same owner is a
  /// no-op, so duplicate "enter" calls collapse into one platform call.
  static Future<void> acquire(ScreenSecurityOwner owner) {
    _owners.add(owner);
    return _scheduleSync();
  }

  /// Drops [owner]'s claim. A token that is not held — a double dispose, or a
  /// release after the screen never acquired — is ignored, so it cannot lower
  /// the bit another screen still needs.
  static Future<void> release(ScreenSecurityOwner owner) {
    _owners.remove(owner);
    return _scheduleSync();
  }

  static Future<void> _scheduleSync() {
    final Future<void> next = _queue.then<void>((_) => _sync());
    // `_sync` never throws; this only keeps one broken link from poisoning the
    // chain for every later acquire/release.
    _queue = next.catchError((Object _) {});
    return _queue;
  }

  static Future<void> _sync() async {
    final bool wanted = _owners.isNotEmpty;
    if (wanted == _applied) return;
    try {
      // `<Object?>`: the Android handler answers `null`, the test fakes answer
      // `true`; a `void` cast would reject the latter.
      await _channel.invokeMethod<Object?>('setSecureFlag', wanted);
      _applied = wanted;
    } catch (error) {
      // No handler on iOS/desktop/web, or the window is already gone. The
      // Dart-side token count stays authoritative for the next update.
      debugPrint(
        'ScreenSecurityService: setSecureFlag($wanted) failed: $error',
      );
    }
  }

  /// Forgets every owner and the applied state. Tests only: production code
  /// releases through the owning screen's lifecycle.
  @visibleForTesting
  static void reset() {
    _owners.clear();
    _applied = false;
    _queue = Future<void>.value();
  }
}
