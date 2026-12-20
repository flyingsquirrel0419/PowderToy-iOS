#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 2 || ! -d $1 || $1 != *.app || $2 != *.ipa ]]; then
  echo "Usage: bash ports/ios-ci/package.sh /path/to/App.app /path/to/output.ipa" >&2
  exit 2
fi

bundle=$1
output=$2
plist="$bundle/Info.plist"
plutil -lint "$plist"
frontend=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")
case "$frontend" in
  ''|.|..|*/*) echo "Invalid CFBundleExecutable" >&2; exit 1 ;;
esac
test -x "$bundle/$frontend"
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist"
/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$plist"
if [[ $(xcrun lipo -archs "$bundle/$frontend") != arm64 ]]; then
  echo "The executable must be a device arm64 build" >&2
  exit 1
fi
build_info=$(xcrun vtool -show-build "$bundle/$frontend")
printf '%s\n' "$build_info"
if ! grep -Eq '^[[:space:]]*platform[[:space:]]+IOS[[:space:]]*$' <<<"$build_info"; then
  echo "The executable is not built for the iOS device platform" >&2
  exit 1
fi
if [[ -e "$bundle/embedded.mobileprovision" || -e "$bundle/_CodeSignature" ]]; then
  echo "Expected an unsigned bundle, without a provisioning profile or resource signature" >&2
  exit 1
fi
signature_info=$(codesign -dv --verbose=4 "$bundle/$frontend" 2>&1 || true)
if grep -Eq '^Authority=' <<<"$signature_info"; then
  echo "Refusing to package a distribution-signed executable" >&2
  exit 1
fi
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/Payload" "$(dirname "$output")"
ditto "$bundle" "$stage/Payload/${bundle##*/}"
# Build into the disposable directory so repeated builds cannot retain stale ZIP entries.
ditto -c -k --norsrc --keepParent "$stage/Payload" "$stage/app.ipa"
unzip -tq "$stage/app.ipa"
unzip -p "$stage/app.ipa" "Payload/${bundle##*/}/Info.plist" | cmp - "$plist"
mv -f "$stage/app.ipa" "$output"
(
  cd "$(dirname "$output")"
  shasum -a 256 "${output##*/}" > "${output##*/}.sha256"
)
