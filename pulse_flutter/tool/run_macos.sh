#!/usr/bin/env bash
# Run NiosMess as a native macOS desktop app.
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  export PATH="$HOME/development/flutter/bin:$PATH"
fi

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter SDK not found. Install it or add it to PATH." >&2
  exit 1
fi

if ! xcode-select -p >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
  echo "Full Xcode is required for macOS builds (Command Line Tools are not enough)." >&2
  echo "Install Xcode from the App Store, then run:" >&2
  echo "  sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer" >&2
  echo "  sudo xcodebuild -runFirstLaunch" >&2
  exit 1
fi

# The OpenMLS pub package downloads prebuilt binaries during its build hook.
export OPENMLS_ALLOW_UNVERIFIED_DOWNLOAD=1

flutter pub get
exec flutter run -d macos "$@"
