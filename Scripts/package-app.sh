#!/bin/sh
set -eu

PROJECT_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
APP_BUNDLE=${1:-"$PROJECT_ROOT/.build/AgentPulse.app"}

if [ -n "${MACOS_SDK_PATH:-}" ]; then
    swift build --package-path "$PROJECT_ROOT" --configuration release --sdk "$MACOS_SDK_PATH"
else
    swift build --package-path "$PROJECT_ROOT" --configuration release
fi

mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$PROJECT_ROOT/.build/release/AgentPulse" "$APP_BUNDLE/Contents/MacOS/AgentPulse"
cp "$PROJECT_ROOT/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf 'Created %s\n' "$APP_BUNDLE"
