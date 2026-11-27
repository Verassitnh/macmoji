#!/bin/bash
set -euo pipefail

APP_NAME="Macmoji"
BUNDLE_ID="com.macmoji.Macmoji"
APP="$HOME/Applications/$APP_NAME.app"
AGENT="$HOME/Library/LaunchAgents/$BUNDLE_ID.plist"
STATE_DIR="$HOME/Library/Application Support/$APP_NAME"
SAVED_GLOBE_SETTING="$STATE_DIR/previous-globe-key-setting"
GLOBE_SHOWS_EMOJI=2
GLOBE_DOES_NOTHING=0
REPO_TARBALL="https://github.com/Verassitnh/macmoji/archive/refs/heads/main.tar.gz"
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

apply_keyboard_settings() {
  local activate=/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings
  [ -x "$activate" ] && "$activate" -u >/dev/null 2>&1 || true
}

stop_agent() {
  launchctl bootout "gui/$(id -u)/$BUNDLE_ID" >/dev/null 2>&1 || true
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
}

restore_globe_key() {
  [ -f "$SAVED_GLOBE_SETTING" ] || return 0
  local previous
  previous="$(cat "$SAVED_GLOBE_SETTING")"
  if [ "$previous" = "unset" ]; then
    defaults delete com.apple.HIToolbox AppleFnUsageType >/dev/null 2>&1 || true
  else
    defaults write com.apple.HIToolbox AppleFnUsageType -int "$previous"
  fi
  rm -f "$SAVED_GLOBE_SETTING"
  apply_keyboard_settings
}

keyboard_layout_count() {
  defaults read com.apple.HIToolbox AppleEnabledInputSources 2>/dev/null | grep -c 'InputSourceKind = "Keyboard Layout"' || true
}

take_over_globe_key() {
  local current current_effective
  current="$(defaults read com.apple.HIToolbox AppleFnUsageType 2>/dev/null || echo unset)"
  if [ "$current" = "unset" ] && [ "$(keyboard_layout_count)" -le 1 ]; then
    current_effective=$GLOBE_SHOWS_EMOJI
  else
    current_effective="$current"
  fi

  if [ "$current_effective" = "$GLOBE_SHOWS_EMOJI" ]; then
    [ -f "$SAVED_GLOBE_SETTING" ] || echo "$current" > "$SAVED_GLOBE_SETTING"
    defaults write com.apple.HIToolbox AppleFnUsageType -int "$GLOBE_DOES_NOTHING"
    defaults write "$BUNDLE_ID" GlobeKeyOpensPicker -bool true
    apply_keyboard_settings
    echo "• Globe (🌐) key now opens $APP_NAME"
  elif [ ! -f "$SAVED_GLOBE_SETTING" ]; then
    defaults write "$BUNDLE_ID" GlobeKeyOpensPicker -bool false
  fi
}

uninstall() {
  stop_agent
  rm -f "$AGENT"
  rm -rf "$APP"
  restore_globe_key
  defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
  tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
  rm -rf "$STATE_DIR"
  echo "$APP_NAME removed. The default emoji picker is back."
}

build_app() {
  command -v swift >/dev/null || { echo "Swift not found. Run: xcode-select --install" >&2; exit 1; }
  echo "• Building…"
  (cd "$ROOT" && swift build -c release --product "$APP_NAME" >/dev/null)
  local binary
  binary="$(cd "$ROOT" && swift build -c release --show-bin-path)/$APP_NAME"

  rm -rf "$APP"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
  cp "$binary" "$APP/Contents/MacOS/$APP_NAME"
  cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
  cp "$ROOT/Resources/emoji.json" "$APP/Contents/Resources/emoji.json"
  codesign --force --sign - --identifier "$BUNDLE_ID" "$APP" >/dev/null 2>&1
}

install_agent() {
  mkdir -p "$(dirname "$AGENT")"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$BUNDLE_ID</string>
  <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/$APP_NAME</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
PLIST
  for _ in 1 2 3 4 5; do
    launchctl bootstrap "gui/$(id -u)" "$AGENT" 2>/dev/null && return 0
    sleep 1
  done
  launchctl bootstrap "gui/$(id -u)" "$AGENT"
}

install() {
  mkdir -p "$STATE_DIR" "$HOME/Applications"
  ensure_sources
  stop_agent
  build_app
  tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
  take_over_globe_key
  install_agent
  echo "• Control-Command-Space and 🌐E now open $APP_NAME"
  echo
  echo "Last step: allow $APP_NAME in System Settings → Privacy & Security → Accessibility."
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" || true
}

case "${1:-}" in
  --uninstall) uninstall ;;
  "") install ;;
  *) echo "Usage: $0 [--uninstall]" >&2; exit 1 ;;
esac
