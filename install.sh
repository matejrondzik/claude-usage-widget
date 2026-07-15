#!/bin/zsh
# Builds ClaudeUsage.app from source and installs it to /Applications,
# including the LaunchServices/chronod registration dance the widget needs.
set -euo pipefail

cd "$(dirname "$0")"

LSREG=/System/Library/Frameworks/CoreServices.framework/Versions/Current/Frameworks/LaunchServices.framework/Versions/Current/Support/lsregister
APP=/Applications/ClaudeUsage.app
BUILT=build/Build/Products/Release/ClaudeUsage.app

if ! command -v xcodegen >/dev/null; then
  if command -v brew >/dev/null; then
    echo "==> Installing xcodegen via Homebrew..."
    brew install xcodegen
  else
    echo "error: xcodegen not found and Homebrew is not installed." >&2
    echo "Install it from https://github.com/yonaskolb/XcodeGen and re-run." >&2
    exit 1
  fi
fi

echo "==> Generating Xcode project..."
xcodegen generate

echo "==> Building (Release, ad-hoc signed)..."
xcodebuild -project ClaudeUsage.xcodeproj -scheme ClaudeUsage \
  -configuration Release -derivedDataPath build \
  CODE_SIGN_IDENTITY="-" build | grep -E "error|warning: |BUILD" || true

[[ -d "$BUILT" ]] || { echo "error: build failed, $BUILT not found" >&2; exit 1; }

echo "==> Installing to /Applications..."
pkill -x ClaudeUsage 2>/dev/null || true
sleep 1
rm -rf "$APP"
cp -R "$BUILT" /Applications/

# Two live registrations of the same bundle id (build dir + /Applications)
# fight over the widget's pluginUUID and the widget disappears from the
# gallery — keep only the installed copy registered.
"$LSREG" -u "$PWD/$BUILT" || true
"$LSREG" -f "$APP"

echo "==> Restarting the widget daemon (chronod)..."
killall chronod 2>/dev/null || true

echo "==> Launching ClaudeUsage..."
open "$APP"

cat <<'EOF'

Done!

Next steps:
  1. If macOS asks whether ClaudeUsage may access "Claude Code-credentials"
     in your keychain, click "Always Allow".
  2. Add the widget: click the clock in the menu bar (Notification Center)
     -> scroll down -> "Edit Widgets" -> search for "Claude".
  3. Optional: add ClaudeUsage to System Settings -> General -> Login Items
     so it starts automatically.
EOF
