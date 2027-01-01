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

# xtool needs a public helper server to talk to Apple. Your password isn't sent to it.
# These are from SideStore's official list. Use the first one this Mac can reach securely.
# osascript checks with the same macOS security rules xtool uses, unlike curl.
reachable() {
  osascript -l JavaScript - "$1/v3/client_info" 2>/dev/null <<'JS' | grep -q client_info
ObjC.import("Foundation");
function run(argv) {
  const url = $.NSURL.URLWithString(argv[0]);
  const request = $.NSURLRequest.requestWithURLCachePolicyTimeoutInterval(url, 1, 15);
  const data = $.NSURLConnection.sendSynchronousRequestReturningResponseError(request, null, null);
  return ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, 4)) || "";
}
JS
}
if [ -z "${XTL_OMNISETTE_URL:-}" ]; then
  echo "Finding a sign-in helper server..."
  for SERVER in https://mac-ani.jkcoxson.com https://new.ani.sidestore.io https://anisette.lillq.me; do
    if reachable "$SERVER"; then
      export XTL_OMNISETTE_URL="$SERVER"
      break
    fi
  done
  if [ -z "${XTL_OMNISETTE_URL:-}" ]; then
    echo "This Mac's clock: $(date -u '+%a, %d %b %Y %H:%M:%S') GMT"
    echo "The actual time:  $(curl -sI https://github.com | tr -d '\r' | sed -n 's/^[Dd]ate: //p')"
    fail "No helper server could be reached securely. If those times differ, fix the clock in System Settings > General > Date & Time. Otherwise, try again later."
  fi
  echo "Using $XTL_OMNISETTE_URL"
fi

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
