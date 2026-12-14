#!/bin/bash
# Keep the entry point last so a truncated download cannot start an installation.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 022

fail() { printf 'MXSwipe: %s\n' "$*" >&2; exit 1; }

download() {
    curl -q --proto '=https' --proto-redir '=https' --fail --silent --show-error \
        --location --max-redirs 5 --max-filesize 33554432 --connect-timeout 15 --max-time 180 --retry 2 -o "$2" "$1" </dev/null
}

cleanup() {
    if [ "$mounted" = yes ]; then
        hdiutil detach "$tmp/volume" -quiet </dev/null || {
            echo "Please eject $tmp/volume in Finder." >&2
            return
        }
    fi
    if [ -n "$stage" ]; then rm -rf "$stage"; fi
    rm -rf "$tmp"
}

check_app() {
    codesign --verify --deep --strict --all-architectures -R='anchor apple generic and identifier "local.mxswipe.app" and certificate leaf[subject.OU] = "XHYN5H3NUH"' "$1"
    spctl --assess --type execute "$1"
    [ "$(plutil -extract CFBundleShortVersionString raw "$1/Contents/Info.plist")" = "$version" ] ||
        fail 'The app version does not match the release.'
}

main() {
    [ "$(uname -s)" = Darwin ] || fail 'Requires macOS 12 or later.'
    [ "$EUID" -ne 0 ] || fail 'Run as your own user without sudo.'
    os=$(sw_vers -productVersion)
    [ "${os%%.*}" -ge 12 ] || fail 'Requires macOS 12 or later.'

    case "${1:-install}" in
        --verify-only) verify=yes ;;
        install) verify=no ;;
        *) fail 'Use install or --verify-only.' ;;
    esac
    if [ "$verify" = no ]; then
        for app in /Applications/MXSwipe.app "$HOME/Applications/MXSwipe.app"; do
            if [ -e "$app" ] || [ -L "$app" ]; then
                # Other projects also ship a bundle named MXSwipe.app.
                if [ -L "$app" ] || [ ! -d "$app" ]; then
                    fail "The path $app is already in use. Nothing was replaced."
                fi
                bundle=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist" 2>/dev/null || true)
                if [ "$bundle" != local.mxswipe.app ]; then
                    fail "A different or unrecognized app occupies $app. Nothing was replaced. Move it aside in Finder before installing MXSwipe for MX Vertical."
                fi
                echo "MXSwipe for MX Vertical is already at $app. Nothing was replaced."
                if [ "$app" = "$HOME/Applications/MXSwipe.app" ]; then
                    echo 'For older installs, see https://github.com/pakhomovld/mxswipe/blob/main/docs/migration.md'
                else
                    echo 'Installed with Homebrew? Run brew upgrade --cask mxswipe. Otherwise, download the latest DMG.'
                fi
                exit 0
            fi
        done
        [ ! -e "$HOME/Library/LaunchAgents/local.mxswipe.agent.plist" ] ||
            fail 'An older LaunchAgent exists. See docs/migration.md before installing.'
        [ -w /Applications ] || fail 'Applications is not writable. Install manually from the DMG in Finder.'
    fi
    tmp=$(mktemp -d /tmp/mxswipe.XXXXXXXX)
    mounted=no
    stage=''
    trap cleanup EXIT
    trap 'exit 1' HUP INT TERM

    # Read the release fields as data. Never evaluate third-party Ruby or shell code.
    download https://raw.githubusercontent.com/pakhomovld/mxswipe/main/Casks/mxswipe.rb "$tmp/cask"
    version=$(awk -F'"' '/^  version "/ {print $2}' "$tmp/cask")
    hash=$(awk -F'"' '/^  sha256 "/ {print $2}' "$tmp/cask")
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$hash" =~ ^[a-f0-9]{64}$ ]] ||
        fail 'Invalid release metadata.'

    echo "Downloading MXSwipe ${version}..."
    download "https://github.com/pakhomovld/mxswipe/releases/download/v$version/MXSwipe.dmg" "$tmp/MXSwipe.dmg"
    echo 'Checking the download and developer signature...'
    (cd "$tmp" && printf '%s  MXSwipe.dmg\n' "$hash" | shasum -a 256 -c -) ||
        fail 'The download did not match the published checksum. Nothing was installed.'
    codesign --verify --strict -R='anchor apple generic and certificate leaf[subject.OU] = "XHYN5H3NUH"' "$tmp/MXSwipe.dmg"
    spctl --assess --type open --context context:primary-signature "$tmp/MXSwipe.dmg"
    mkdir "$tmp/volume"
    hdiutil attach "$tmp/MXSwipe.dmg" -readonly -nobrowse -quiet -mountpoint "$tmp/volume" </dev/null
    mounted=yes
    src="$tmp/volume/MXSwipe.app"
    [ -d "$src" ] && [ ! -L "$src" ] || fail 'Missing app in disk image.'
    check_app "$src"
    if [ "$verify" = yes ]; then
        echo "Verified MXSwipe $version."
        exit 0
    fi
    stage=$(mktemp -d /Applications/.mxswipe.XXXXXXXX)
    ditto "$src" "$stage/MXSwipe.app"
    check_app "$stage/MXSwipe.app"
    dest=/Applications/MXSwipe.app
    [ ! -e "$dest" ] && [ ! -L "$dest" ] || fail 'Destination already exists.'
    mv -n "$stage/MXSwipe.app" /Applications/
    [ ! -e "$stage/MXSwipe.app" ] || fail 'Could not install the app.'
    check_app "$dest"
    echo "Installed MXSwipe $version for MX Vertical. Opening the app..."
    echo 'Connect your mouse over Bluetooth and follow Setup Assistant to enable gestures.'
    open "$dest"
}

main "$@"
