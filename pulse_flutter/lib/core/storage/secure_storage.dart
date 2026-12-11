import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Shared [FlutterSecureStorage] instance for the whole app.
///
/// macOS builds signed ad-hoc (no Apple Developer team) cannot use the
/// data-protection keychain: Security.framework returns
/// `errSecMissingEntitlement (-34018)` as soon as the app touches
/// `kSecUseDataProtectionKeychain`. The legacy login keychain works without a
/// provisioning profile, so macOS falls back to it. iOS/Android keep the
/// plugin defaults.
///
/// Replace `const FlutterSecureStorage()` with [defaultSecureStorage] so every
/// caller gets the same behaviour.
const FlutterSecureStorage defaultSecureStorage = FlutterSecureStorage(
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);
