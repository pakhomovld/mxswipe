#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-local}
profile=${NOTARY_PROFILE:-MXSwipe}
case "$mode" in
    local) ;;
    signed)
        source_sha=$(git rev-parse HEAD)
        [ -z "$(git status --porcelain)" ] || { echo 'Commit or stash changes before signing.'; exit 1; }
        ids=$(security find-identity -v -p codesigning | awk '/"Developer ID Application: / {print $2}')
        identity=${SIGN_ID:-$ids}
        if ! [[ "$identity" =~ ^[0-9a-fA-F]{40}$ ]] || ! grep -Fxq "$identity" <<<"$ids"; then
            echo "Select one valid Developer ID Application identity via SIGN_ID (SHA-1)." >&2
            exit 1
        fi
        xcrun notarytool history --keychain-profile "$profile" >/dev/null
        ;;
    *) echo 'Use local or signed.' >&2; exit 1;;
esac
make test
mkdir -p build
tmp=$(mktemp -d build/package.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
make -B all BUILD="$tmp/out" ARCHS="-arch arm64 -arch x86_64"
mkdir "$tmp/volume"
app="$tmp/volume/MXSwipe.app"
mv "$tmp/out/MXSwipe.app" "$app"
bash tools/check-arch.sh "$app/Contents/MacOS/mxswipe"
ln -s /Applications "$tmp/volume/Applications"
stapler_retry(){
    local delay status
    for delay in 5 15 30 0; do
        if xcrun stapler "$1" "$2"; then return 0; else status=$?; fi
        if [ "$delay" -eq 0 ]; then
            echo "Stapler $1 failed after four attempts. Check connectivity to Apple and rerun make signed-dmg before publishing." >&2
            return "$status"
        fi
        echo "Stapler $1 failed ($status). Retrying in ${delay}s without resubmitting." >&2
        sleep "$delay"
    done
}
notarize(){
    xcrun notarytool submit "$1" --keychain-profile "$profile" --wait --output-format plist > "$tmp/result.plist" || {
        cat "$tmp/result.plist" >&2; return 1;
    }
    cat "$tmp/result.plist"
    [ "$(plutil -extract status raw "$tmp/result.plist")" = Accepted ] || return 1
    stapler_retry staple "$2" || return $?
    stapler_retry validate "$2"
}
dmg="$tmp/MXSwipe.dmg"
if [ "$mode" = signed ]; then
    codesign --force --timestamp --options runtime --sign "$identity" "$app"
    codesign --verify --strict --all-architectures -R='anchor apple generic and identifier "local.mxswipe.app" and certificate leaf[subject.OU] = "XHYN5H3NUH"' "$app"
    ditto -c -k --keepParent "$app" "$tmp/submit.zip"
    notarize "$tmp/submit.zip" "$app"
    spctl --assess --type execute --verbose "$app"
fi
codesign --verify --strict --verbose "$app"
hdiutil create -volname MXSwipe -srcfolder "$tmp/volume" -fs HFS+ -format UDZO "$dmg"
hdiutil verify "$dmg"
out=build/MXSwipe-local.dmg
if [ "$mode" = signed ]; then
    codesign --timestamp --sign "$identity" "$dmg"
    notarize "$dmg" "$dmg"
    codesign --verify --verbose "$dmg"
    spctl --assess --type open --context context:primary-signature --verbose "$dmg"
    out=build/MXSwipe.dmg
fi
mv -f "$dmg" "$out"
shasum -a 256 "$out"
if [ "$mode" = signed ]; then
    [ "$(git rev-parse HEAD)" = "$source_sha" ] && [ -z "$(git status --porcelain)" ] ||
        { echo 'Checkout changed during packaging. Rebuild before publishing.'; exit 1; }
    printf '%s %s\n' "$source_sha" "$(shasum -a 256 "$out" | awk '{print $1}')" > "$tmp/provenance"
    mv -f "$tmp/provenance" build/MXSwipe.provenance
fi
