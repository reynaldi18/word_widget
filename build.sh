#!/bin/bash
# Builds "Word Widget.app" (menu bar app + native macOS widget) with your own Apple ID.
#
#   ./build.sh             build into build/
#   ./build.sh --install   also copy to /Applications and (re)launch
#
# Signing team, in order of preference:
#   1. TEAM_ID environment variable   (TEAM_ID=ABCDE12345 ./build.sh)
#   2. the team saved in .team-id     (written the first time you choose one; not committed)
#   3. the only team Xcode is signed in to, or a list to choose from
set -euo pipefail
cd "$(dirname "$0")"

for tool in xcodebuild xcodegen; do
  if ! command -v "$tool" >/dev/null; then
    echo "✗ '$tool' not found."
    [ "$tool" = xcodegen ] && echo "  Install it with:  brew install xcodegen"
    [ "$tool" = xcodebuild ] && echo "  Install Xcode from the App Store, then run:  sudo xcode-select -s /Applications/Xcode.app"
    exit 1
  fi
done

# ---- Pick the signing team -------------------------------------------------
if [ -z "${TEAM_ID:-}" ] && [ -f .team-id ]; then
  TEAM_ID="$(tr -d '[:space:]' < .team-id)"
fi

if [ -z "${TEAM_ID:-}" ]; then
  TEAMS="$(python3 Tools/list_teams.py)"
  COUNT="$(printf '%s' "$TEAMS" | grep -c . || true)"
  if [ "$COUNT" -eq 0 ]; then
    echo "✗ Xcode isn't signed in to an Apple ID."
    echo "  Open Xcode → Settings → Accounts, add your Apple ID (free is fine), then run this again."
    exit 1
  elif [ "$COUNT" -eq 1 ]; then
    TEAM_ID="$(printf '%s' "$TEAMS" | cut -f1)"
  elif [ -t 0 ]; then
    echo "Xcode is signed in to several teams. Which one should sign Word Widget?"
    i=1
    while IFS=$'\t' read -r id name; do
      echo "  $i) $name ($id)"
      i=$((i + 1))
    done <<< "$TEAMS"
    read -r -p "Number: " choice
    TEAM_ID="$(printf '%s\n' "$TEAMS" | sed -n "${choice}p" | cut -f1)"
    [ -n "$TEAM_ID" ] || { echo "✗ Invalid choice."; exit 1; }
  else
    echo "✗ Several teams found; run again with TEAM_ID=<id> ./build.sh"
    printf '%s\n' "$TEAMS" | sed 's/^/    /'
    exit 1
  fi
  echo "$TEAM_ID" > .team-id
  echo "→ Using team $TEAM_ID (saved in .team-id)"
fi
export TEAM_ID
export BUNDLE_ID="${BUNDLE_ID:-app.wordwidget.mac}"   # change if Xcode says the identifier is taken

# ---- Build -----------------------------------------------------------------
if [ ! -f Resources/AppIcon.icns ]; then
  echo "→ Rendering icon…"
  ICONSET="build/AppIcon.iconset"
  mkdir -p "$ICONSET"
  swift Tools/make_icon.swift build/icon_1024.png
  for s in 16 32 128 256 512; do
    sips -z $s $s build/icon_1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d build/icon_1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
fi

echo "→ Generating Xcode project…"
xcodegen generate --quiet

echo "→ Building (team $TEAM_ID)…"
xcodebuild -project WordWidget.xcodeproj -scheme WordWidget -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build/DerivedData \
  -allowProvisioningUpdates -quiet build

APP="build/DerivedData/Build/Products/Release/Word Widget.app"
echo "✓ Built $APP"

if [ "${1:-}" = "--install" ]; then
  pkill -x "Word Widget" 2>/dev/null || true
  sleep 1
  rm -rf "/Applications/Word Widget.app"
  ditto "$APP" "/Applications/Word Widget.app"
  open "/Applications/Word Widget.app"
  echo "✓ Installed to /Applications and launched"
  echo "  Add the widget: right-click the desktop → Edit Widgets… → search \"Word Widget\"."
fi
