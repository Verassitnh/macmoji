#!/bin/bash
set -euo pipefail

APP_NAME="Macmoji"
BUNDLE_ID="com.macmoji.inputmethod.Macmoji"
APP="$HOME/Library/Input Methods/$APP_NAME.app"
BINARY="$APP/Contents/MacOS/$APP_NAME"
REPO_TARBALL="https://github.com/Verassitnh/macmoji/archive/refs/heads/main.tar.gz"

LEGACY_BUNDLE_ID="com.macmoji.Macmoji"
LEGACY_APP="$HOME/Applications/$APP_NAME.app"
LEGACY_AGENT="$HOME/Library/LaunchAgents/$LEGACY_BUNDLE_ID.plist"
LEGACY_STATE_DIR="$HOME/Library/Application Support/$APP_NAME"
LEGACY_GLOBE_SETTING="$LEGACY_STATE_DIR/previous-globe-key-setting"

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
ROOT="$([ -n "$SCRIPT_PATH" ] && cd "$(dirname "$SCRIPT_PATH")" && pwd || true)"
DOWNLOAD_DIR=""

cleanup_download() {
  [ -n "$DOWNLOAD_DIR" ] && rm -rf "$DOWNLOAD_DIR"
  return 0
}

ensure_sources() {
  [ -n "$ROOT" ] && [ -f "$ROOT/Sources/Macmoji/main.swift" ] && return 0
  DOWNLOAD_DIR="$(mktemp -d)"
  trap cleanup_download EXIT
  echo "• Downloading…"
  curl -fsSL "$REPO_TARBALL" | tar -xz -C "$DOWNLOAD_DIR" --strip-components 1
  ROOT="$DOWNLOAD_DIR"
}

remove_legacy_app() {
  launchctl bootout "gui/$(id -u)/$LEGACY_BUNDLE_ID" >/dev/null 2>&1 || true
  [ -e "$LEGACY_AGENT" ] || [ -e "$LEGACY_APP" ] || return 0
  rm -f "$LEGACY_AGENT"
  rm -rf "$LEGACY_APP"
  if [ -f "$LEGACY_GLOBE_SETTING" ]; then
    local previous
    previous="$(cat "$LEGACY_GLOBE_SETTING")"
    if [ "$previous" = "unset" ]; then
      defaults delete com.apple.HIToolbox AppleFnUsageType >/dev/null 2>&1 || true
    else
      defaults write com.apple.HIToolbox AppleFnUsageType -int "$previous"
    fi
  fi
  defaults delete "$LEGACY_BUNDLE_ID" >/dev/null 2>&1 || true
  tccutil reset Accessibility "$LEGACY_BUNDLE_ID" >/dev/null 2>&1 || true
  rm -rf "$LEGACY_STATE_DIR"
  echo "• Removed the old background version"
}

stop_running() {
  pkill -f "$BINARY" >/dev/null 2>&1 || true
}

build_app() {
  command -v swift >/dev/null || { echo "Swift not found. Run: xcode-select --install" >&2; exit 1; }
  echo "• Building…"
  local build_log
  if ! build_log="$(cd "$ROOT" && swift build -c release --product "$APP_NAME" 2>&1)"; then
    echo "$build_log" >&2
    exit 1
  fi
  local binary
  binary="$(cd "$ROOT" && swift build -c release --show-bin-path)/$APP_NAME"

  rm -rf "$APP"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
  cp "$binary" "$BINARY"
  cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
  cp "$ROOT/Resources/emoji.json" "$ROOT/Resources/MenuIcon.tiff" "$ROOT/Resources/Macmoji.icns" "$ROOT/Resources/Assets.car" "$APP/Contents/Resources/"
  codesign --force --sign - --identifier "$BUNDLE_ID" "$APP" >/dev/null 2>&1
}

install() {
  ensure_sources
  remove_legacy_app
  stop_running
  mkdir -p "$(dirname "$APP")"
  build_app
  if "$BINARY" --install 2>/dev/null; then
    echo "• Macmoji is now your input source"
  else
    echo "• Installed. Add Macmoji in System Settings → Keyboard → Input Sources → Edit…"
  fi
  echo
  echo "Type :joy: anywhere to get 😂, or press ⌃⌘Space for the picker."
}

uninstall() {
  [ -x "$BINARY" ] && "$BINARY" --uninstall 2>/dev/null || true
  stop_running
  rm -rf "$APP"
  defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
  security delete-generic-password -s "$BUNDLE_ID" >/dev/null 2>&1 || true
  remove_legacy_app
  echo "$APP_NAME removed. Switch back to your keyboard layout from the input menu if needed."
}

case "${1:-}" in
  --uninstall) uninstall ;;
  "") install ;;
  *) echo "Usage: install.sh [--uninstall]" >&2; exit 1 ;;
esac
