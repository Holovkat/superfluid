#!/usr/bin/env bash
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_dir="${SUPERFLUID_APP_DIR:-/Applications/Superfluid Menu Bar.app}"
build_dir="$root_dir/.build/release"
bundle_id="com.tonyholovka.superfluid.menubar"

if [[ ! -f "$root_dir/Resources/AppIcon.icns" ]]; then
  swift "$root_dir/scripts/generate_icon.swift"
fi

swift build -c release --package-path "$root_dir"

# Stop only an existing Superfluid Menu Bar UI process — NEVER touch `superfluid serve`.
if pgrep -f "$app_dir/Contents/MacOS/SuperfluidMenuBar" >/dev/null 2>&1; then
  /usr/bin/osascript -e "tell application id \"$bundle_id\" to quit" >/dev/null 2>&1 || true
  for _ in {1..40}; do
    if ! pgrep -f "$app_dir/Contents/MacOS/SuperfluidMenuBar" >/dev/null 2>&1; then break; fi
    sleep 0.25
  done
  if pgrep -f "$app_dir/Contents/MacOS/SuperfluidMenuBar" >/dev/null 2>&1; then
    pkill -TERM -f "$app_dir/Contents/MacOS/SuperfluidMenuBar" || true
    sleep 0.5
  fi
fi

mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$build_dir/SuperfluidMenuBar" "$app_dir/Contents/MacOS/SuperfluidMenuBar"
cp "$root_dir/Resources/Info.plist" "$app_dir/Contents/Info.plist"
cp "$root_dir/Resources/AppIcon.icns" "$app_dir/Contents/Resources/AppIcon.icns"
if [[ -f "$root_dir/Resources/SuperfluidWave.svg" ]]; then
  cp "$root_dir/Resources/SuperfluidWave.svg" "$app_dir/Contents/Resources/SuperfluidWave.svg"
fi
if [[ -d "$root_dir/Resources/jev" ]]; then
  rm -rf "$app_dir/Contents/Resources/jev"
  mkdir -p "$app_dir/Contents/Resources/jev"
  rsync -a --exclude='__pycache__' --exclude='*.pyc' --exclude='.DS_Store' \
    "$root_dir/Resources/jev/" "$app_dir/Contents/Resources/jev/"
fi
chmod +x "$app_dir/Contents/MacOS/SuperfluidMenuBar"

/usr/bin/codesign --force --deep --sign - --identifier "$bundle_id" "$app_dir"

login_agent="$HOME/Library/LaunchAgents/$bundle_id.plist"
if [[ -f "$login_agent" ]]; then
  account_uid="$(id -u)"
  launchctl bootout "gui/$account_uid" "$login_agent" >/dev/null 2>&1 || true
  launchctl bootstrap "gui/$account_uid" "$login_agent"
  for _ in {1..40}; do
    if pgrep -f "$app_dir/Contents/MacOS/SuperfluidMenuBar" >/dev/null 2>&1; then break; fi
    sleep 0.25
  done
else
  open "$app_dir"
fi

echo "Installed: $app_dir"
