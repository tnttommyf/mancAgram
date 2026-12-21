#!/usr/bin/env bash
# Verify one APK offline before private hand-off. Requires SDK Build Tools on PATH.
set -euo pipefail
apk=${1:?Provide a release APK}
expected=3a3a412f65310ff1746aab8bcc5aa7d4d5af79560a9630730d6040563c441604
certificates=$(apksigner verify --verbose --print-certs "$apk")
fingerprint=$(printf '%s\n' "$certificates" | awk '/^Signer #[0-9]+ certificate SHA-256 digest:/ {print tolower($NF)}')
[[ "$fingerprint" == "$expected" ]] || { echo "Signing identity mismatch" >&2; exit 1; }
metadata=$(aapt dump badging "$apk")
grep -q "^package: name='com\.mancagram\.app'" <<<"$metadata"
grep -q "^application-label:'mancAgram'" <<<"$metadata"
if grep -Eq 'application-debuggable|android\.permission\.(ACCESS_(FINE|COARSE|BACKGROUND)_LOCATION|READ_CONTACTS|WRITE_CONTACTS)' <<<"$metadata"; then
  echo "Permission or debug check failed" >&2
  exit 1
fi
echo 'APK identity, permissions and signing certificate verified.'
