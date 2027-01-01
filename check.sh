#!/bin/bash
# Shows why this Mac refuses a secure connection. It only reads, and changes nothing.
echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "Last restart: $(who -b | sed 's/.*boot *//')"
D=/private/var/protected/trustd/SupplementalsAssets
echo "Apple trust update: $(ls -lT "$D" 2>&1 | tail -n +2 | awk '{print $6, $7, $9, $10}' | head -1 | grep . || echo none found)"
for H in ${1:-www.apple.com github.com www.google.com www.cloudflare.com mac-ani.jkcoxson.com ani.sidestore.io}; do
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
echo "End of check."
