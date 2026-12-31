#!/bin/bash
# Packs a signed app of the variant PI_VARIANT names (scripts/variant.sh) into build/dist/<its file name>.dmg, the
# volume named after the app (`Pi-Roam-Dev.dmg`, volume "Pi Roam Dev"): HFS+ (APFS compresses to more than twice the
# size), lzfse (ULFO) rather than LZMA (ULMO), since Gatekeeper's first check and the move to Applications decompress
# every file: ULMO saves 14 MB but makes each take close to a minute instead of seconds. Signed with the identity of
# scripts/signing-identity.sh, or unsigned without one; the app goes in as it is, never signed again. Notarizing and
# stapling the DMG are CI's. The image is built in a scratch folder and moved into place only once every check passed,
# so a failed run leaves no DMG. An app for Intel Macs (PI_ARCH=x86_64, scripts/arch.sh) goes into a DMG named for
# them, beside the one for Apple silicon.
#
#   ./scripts/dmg.sh <app>   → build/dist/Pi-Roam-Dev.dmg (PI_VARIANT=public: build/dist/Pi-Roam.dmg; PI_ARCH=x86_64:
#                              build/dist/Pi-Roam-Dev-x86_64.dmg)
set -euo pipefail
unset CDPATH
[ $# = 1 ] || {
	echo "usage: dmg.sh <app> (the identity: scripts/signing-identity.sh)" >&2
	exit 1
}
app="$(cd "$1" && pwd)"
cd "$(dirname "$0")/.."
source scripts/signing-identity.sh
source scripts/variant.sh
source scripts/arch.sh
load_variant || exit 1
load_arch || exit 1
load_signing_settings || exit 1
resolved="$(signing_identity)" || exit 1
identity="${resolved%% *}"
fail() {
	echo "dmg: $*" >&2
	exit 1
}
dmg="build/dist/$file_name.dmg"
[ "$arch" = arm64 ] || dmg="build/dist/$file_name-$arch.dmg"
rm -f "$dmg"
mkdir -p build/dist
# The app is of the Macs its DMG is named for, as sign-app.sh checks of the app it signs.
[ "$(lipo -archs "$app/Contents/MacOS/$product_name" 2>/dev/null)" = "$arch" ] ||
	fail "$app is no app of $arch (PI_ARCH)"
# Beside build/dist, on its volume, so the last step is a rename.
work="$(mktemp -d build/dmg-XXXXXX)"
trap 'rm -rf "$work"' EXIT
ditto "$app" "$work/stage/$app_name"
# The copy that goes into the image, verified as it is (scripts/bounded: a stalled volume fails the run).
scripts/bounded 600 codesign --verify --deep --strict "$work/stage/$app_name" ||
	fail "$app is not validly signed (scripts/sign-app.sh)"
ln -s /Applications "$work/stage/Applications"
# Not -quiet: that hides hdiutil's own error too, and a failed create then fails the job without a word (2026-12-16).
scripts/bounded 900 hdiutil create -volname "$product_name" -srcfolder "$work/stage" -fs HFS+ -format ULFO \
	"$work/out.dmg"
# With an identity the signature asks Apple's timestamp service.
if [ "$identity" != "-" ]; then
	scripts/bounded 300 codesign --force --sign "$identity" --timestamp --identifier "$bundle_id.dmg" "$work/out.dmg"
fi
bytes="$(stat -f %z "$work/out.dmg")"
[ "$bytes" -le 150000000 ] || fail "the DMG is $bytes bytes, above the 150 MB limit"
mv "$work/out.dmg" "$dmg"
echo "$dmg: $bytes bytes"
