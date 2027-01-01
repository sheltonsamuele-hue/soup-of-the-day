#!/bin/bash
# Downloads the latest Soup of the Day project and opens it in Xcode.
# Run it again to get a newer version. It keeps the team you picked for signing.
set -euo pipefail

URL="https://github.com/sheltonsamuele-hue/soup-of-the-day/releases/latest/download/SoupOfTheDay-Xcode.zip"
FOLDER="$HOME/SoupOfTheDay"
PROJECT="SoupOfTheDay.xcodeproj/project.pbxproj"

fail() { echo "Error: $*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "Run this on your Mac."
[ -d /Applications/Xcode.app ] || fail "Xcode isn't in the Applications folder yet. Move it there, open it once, then run this again."
! pgrep -xq Xcode || fail "Quit Xcode first (Xcode menu > Quit Xcode), then run this again."
if [ -e "$FOLDER" ] && [ ! -f "$FOLDER/$PROJECT" ]; then
  fail "There is already something else at $FOLDER. Rename it, then run this again."
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
echo "Downloading the latest Soup of the Day..."
curl -fL --progress-bar -o "$WORK/project.zip" "$URL"
unzip -q "$WORK/project.zip" -d "$WORK"
NEW="$WORK/SoupOfTheDay"
[ -f "$NEW/$PROJECT" ] || fail "The download is incomplete. Run this again."

if [ -f "$FOLDER/$PROJECT" ]; then
  TEAM="$(sed -nE 's/.*DEVELOPMENT_TEAM = "?([A-Z0-9]{10})"?;.*/\1/p' "$FOLDER/$PROJECT" | head -1)"
  if [ -n "$TEAM" ]; then
    sed -E "s/DEVELOPMENT_TEAM = \"\";/DEVELOPMENT_TEAM = $TEAM;/" "$NEW/$PROJECT" > "$WORK/pbxproj"
    cp "$WORK/pbxproj" "$NEW/$PROJECT"
  fi
  rm -rf "$FOLDER"
fi
mv "$NEW" "$FOLDER"
echo "Opening it in Xcode..."
open -a /Applications/Xcode.app "$FOLDER/SoupOfTheDay.xcodeproj"
