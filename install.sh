#!/bin/bash
# Installs or renews Soup of the Day on a connected iPhone, with a free Apple ID.
# Run it again within 7 days to renew. Your tasks stay on the phone.
set -euo pipefail

REPO="sheltonsamuele-hue/soup-of-the-day"
XTOOL_VERSION="2.0.0-beta.6"
XTOOL_SHA256="acae26b8cbaf170d8c38d66fe504950936de4ddb9e0ba57a2aecb56abd0f73d9"
SUPPORT="$HOME/Library/Application Support/SoupOfTheDay"
XTOOL_DIR="$SUPPORT/xtool-$XTOOL_VERSION"
# The app itself opens a window. This script inside it runs xtool in Terminal.
XTOOL="$XTOOL_DIR/xtool.app/Contents/Resources/bin/xtool"

fail() { echo "Error: $*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "Run this on your Mac."
MACOS="$(sw_vers -productVersion)"
[ "${MACOS%%.*}" -ge 14 ] || fail "This needs macOS 14 or later. You have $MACOS. Update in System Settings > General > Software Update."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ ! -x "$XTOOL" ]; then
  echo "Downloading xtool $XTOOL_VERSION (about 56 MB)..."
  curl -fL --progress-bar -o "$WORK/xtool.zip" \
    "https://github.com/xtool-org/xtool/releases/download/$XTOOL_VERSION/xtool.app.zip"
  echo "$XTOOL_SHA256  $WORK/xtool.zip" | shasum -a 256 -c - >/dev/null || fail "The xtool download didn't match its expected checksum."
  mkdir -p "$WORK/xtool"
  ditto -x -k "$WORK/xtool.zip" "$WORK/xtool"
  mkdir -p "$SUPPORT"
  rm -rf "$XTOOL_DIR"
  mv "$WORK/xtool" "$XTOOL_DIR"
fi

echo "Downloading the latest Soup of the Day..."
curl -fL --progress-bar -o "$WORK/SoupOfTheDay.ipa" \
  "https://github.com/$REPO/releases/latest/download/SoupOfTheDay.ipa"

STATUS="$("$XTOOL" auth status)"
if [ "${1:-}" = "--login" ] || ! grep -q "^Logged in" <<<"$STATUS"; then
  echo "Sign in with the Apple ID you want to use for installing."
  "$XTOOL" auth login --mode password
fi

echo "Connect your iPhone with a cable, unlock it, and tap Trust if asked."
if ! "$XTOOL" install --usb "$WORK/SoupOfTheDay.ipa"; then
  fail "The install didn't finish. If the message above mentions signing in, run this again with --login at the end."
fi

echo "Done. Run this again before $(date -v+7d '+%A, %B %-d') to keep the app opening."
