#!/bin/bash
# Shows why this Mac refuses a secure connection. It only reads, and changes nothing.
echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "Last restart: $(who -b | sed 's/.*boot *//')"
D=/private/var/protected/trustd/SupplementalsAssets
echo "Certificate log list: built-in $(defaults read /System/Library/Security/Certificates.bundle/Contents/Resources/AssetVersion MobileAssetContentVersion 2>/dev/null)"
plutil -p "$D/OTAPKIContext.plist" 2>&1 | grep -E 'Version|CheckIn|Request.*Supp|rror' | sed 's/com.apple.MobileAsset.//' | cut -c1-110
for H in ${1:-www.apple.com github.com www.google.com www.cloudflare.com mac-ani.jkcoxson.com}; do
  C="$(curl -s -m 8 -o /dev/null -w '%{http_code}' "https://$H/")"
  A="$(osascript -l JavaScript - "https://$H/" 2>&1 <<'JS'
ObjC.import("Foundation");
function run(a) { const d = $.NSData.dataWithContentsOfURL($.NSURL.URLWithString(a[0])); return d.isNil() ? "REFUSED" : "ok"; }
JS
)"
  echo "  $H: $A (curl $C)"
done
echo "Reasons macOS gave:"
log show --last 1m --style compact --predicate 'eventMessage CONTAINS "Trust evaluate failure"' 2>/dev/null \
  | grep -o 'Trust evaluate failure: .*' | cut -c1-150 | sort | uniq -c | head -8
echo "Update attempts:"
log show --last 15m --style compact --predicate 'process == "trustd" AND category == "OTATrust"' 2>/dev/null \
  | grep -E 'fail|too recent|disabled|updating asset|finished update|unable to (query|write)' | sed 's/.*OTATrust\] //' | cut -c1-150 | sort | uniq -c | head -8
echo "End of check."
