#!/bin/bash
# Shows why this Mac refuses a secure connection. Reads only, changes nothing.
echo "macOS $(sw_vers -productVersion) $(sw_vers -buildVersion), up $(uptime | sed -E 's/.*up +([^,]*),.*/\1/')"
echo "Trust list: $(defaults read /System/Library/Security/Certificates.bundle/Contents/Resources/AssetVersion MobileAssetContentVersion 2>/dev/null || echo unknown)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
for H in www.apple.com github.com www.google.com www.cloudflare.com mac-ani.jkcoxson.com new.ani.sidestore.io ani.sidestore.io; do
  C="$(curl -s -m 8 -o /dev/null -w '%{http_code}' "https://$H/")"
  A="$(osascript -l JavaScript - "https://$H/" 2>&1 <<'JS'
ObjC.import("Foundation");
function run(a) { const d = $.NSData.dataWithContentsOfURL($.NSURL.URLWithString(a[0])); return d.isNil() ? "no" : "yes"; }
JS
)"
  echo | openssl s_client -connect "$H:443" -servername "$H" -showcerts 2>/dev/null > "$WORK/all"
  awk -v d="$WORK" '/BEGIN CERT/{n++; f=1} f{print > (d "/c" n ".pem")} /END CERT/{f=0}' "$WORK/all"
  ARGS=(); for F in "$WORK"/c*.pem; do [ -f "$F" ] && ARGS+=(-c "$F"); done
  V="$(security verify-cert "${ARGS[@]}" -p ssl -n "$H" 2>&1 | grep -v '^$' | tail -1 | cut -c1-60)"
  rm -f "$WORK"/c*.pem
  echo "$H curl=$C apple=$A | $V"
done
echo "Reasons:"
log show --last 2m --style compact --predicate 'process == "trustd" OR (process == "osascript" AND eventMessage CONTAINS[c] "trust")' 2>/dev/null | grep -iE "fail|error|CT|transparen|revok|not trusted" | sed -E 's/^.{0,60}\] *//' | cut -c1-150 | sort | uniq -c | sort -rn | head -6
