#!/bin/sh
set -eu

PROJECT_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OUTPUT_DIRECTORY=${1:-"$PROJECT_ROOT/.build"}
APP_BUNDLE="$OUTPUT_DIRECTORY/AgentPulse.app"
DMG_PATH="$OUTPUT_DIRECTORY/AgentPulse.dmg"
STAGING_DIRECTORY=$(mktemp -d "${TMPDIR:-/tmp}/AgentPulse-dmg.XXXXXX")

cleanup() {
    rm -rf "$STAGING_DIRECTORY"
}
trap cleanup EXIT HUP INT TERM

mkdir -p "$OUTPUT_DIRECTORY"
"$PROJECT_ROOT/Scripts/package-app.sh" "$APP_BUNDLE"
ditto "$APP_BUNDLE" "$STAGING_DIRECTORY/AgentPulse.app"
hdiutil create -volname "AgentPulse" -srcfolder "$STAGING_DIRECTORY" -ov -format UDZO "$DMG_PATH"
printf 'Created %s\n' "$DMG_PATH"
