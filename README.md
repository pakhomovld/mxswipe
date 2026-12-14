# MXSwipe 1.1.0

[![macOS build](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml/badge.svg)](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml)

A macOS menu bar utility for one Logitech MX Vertical connected over Bluetooth.
The top button opens Mission Control on a short click. Hold it and move left to go to the next Space, or right to return. Scroll events stay with macOS.

## Standalone installation

Download [MXSwipe.dmg](https://github.com/pakhomovld/mxswipe/releases/download/v1.1.0/MXSwipe.dmg), drag MXSwipe into Applications, eject the image, then open the installed app. The universal app and DMG are notarized by Apple. If upgrading from control.sh, follow the migration steps below before copying the app.

### Homebrew

Homebrew 6 requires [explicit trust](https://docs.brew.sh/Tap-Trust) for third-party casks by default. Review [the cask](Casks/mxswipe.rb) before granting trust to MXSwipe. Skip the tap command if the repository is already tapped.

    brew tap pakhomovld/mxswipe https://github.com/pakhomovld/mxswipe.git
    brew trust --cask pakhomovld/mxswipe/mxswipe
    brew fetch --cask pakhomovld/mxswipe/mxswipe

After the download succeeds, complete the migration below if you used control.sh. Then install and launch the app.

    brew install --cask pakhomovld/mxswipe/mxswipe
    open /Applications/MXSwipe.app

### Moving from control.sh

First prepare the DMG or verify the cask is available. Release the mouse button. From the updated repo run `bash control.sh retire` before installing the standalone copy. This stops the user agent and preserves the old app and plist together without replacing older backups. Save the printed resume command. If you need to go back, disable Launch at Login, quit and remove the standalone app, then run that command. Avoid launching a copy from build/ or the mounted image.

### First launch

Use macOS Permissions → Setup Assistant to review Accessibility and Input Monitoring. Select the copy in /Applications when granting access. Use Launch at Login on macOS 13+ or add the app manually to Login Items on macOS 12. The legacy service keeps its existing LaunchAgent instead. Turn off Launch at Login before uninstalling.

MXSwipe → Check for Updates opens a prompt when a newer version exists. Check GitHub Daily is optional and off by default. Only the release metadata is queried. No mouse events or preferences are sent. Updates are installed manually from Releases or with `brew upgrade --cask mxswipe`.

## Legacy source installation and upgrade from 0.4

Designed for macOS 12+ with Xcode Command Line Tools and Python 3. The app is compiled and signed locally. No sudo or external runtime packages are required. Quit Logi Options+ and stop any foreground MXSwipe test process. The installer handles the previous MXSwipe LaunchAgent.

    git clone https://github.com/pakhomovld/mxswipe.git
    cd mxswipe
    bash control.sh install

Allow MXSwipe.app in System Settings → Privacy & Security → Accessibility and Input Monitoring. If macOS remembers an old entry after changing the local signature, remove the old MXSwipe entry and add the new app from ~/Applications. This app reads Logitech mouse reports and posts Control + arrow shortcuts. It does not record keyboard input. The app uses the network only for requested update checks.

    bash control.sh restart
    bash control.sh status

Look for the mouse symbol in the menu bar. Use “Reconnect” after a Bluetooth issue. If a gesture does nothing, verify the matching macOS Mission Control keyboard shortcut on the display under the pointer.

## Controls

| Menu item | Purpose |
| --- | --- |
| Swipe Threshold | Sensor counts required for a swipe. Default 55. Lower values mean less movement. |
| Button Actions | Configure tap, left, right, up and down independently. Vertical gestures start disabled. |
| Swap Left and Right | Swap horizontal assignments. |
| Sensor | Change DPI on sensor 0. A read-back checks the result. |
| Show Battery in Menu Bar | Show the percentage alongside the icon when available. |
| Refresh Battery and DPI | Request a fresh reading. Close and reopen the menu after the request. |
| Pause Gestures | Suppress the assigned shortcuts until resumed. The top button remains diverted. |

Settings for gestures, threshold and battery display use NSUserDefaults. DPI is read from the device. It is not overwritten at login. Changing DPI may change the physical distance of a swipe. Some firmware reports only a battery level or no status. The utility uses HID++ 0x1B04, 0x1000, 0x1004 and 0x2201. Battery is read after connection and every five minutes when idle. Raw motion without a button notification can recover a swipe. It cannot trigger a click. Other apps that remap this button may interfere.

## Lifecycle

The installer builds and verifies the app before replacing the previous version. It saves one previous app and agent under ~/Library/Application Support/MXSwipe/previous. Keep this backup outside the repository. A new installation refuses to overwrite an existing backup. No admin account is needed.

    bash control.sh stop
    bash control.sh start
    bash control.sh rollback

Rollback restores the saved app and LaunchAgent, including 0.4 if present. If there is no earlier installation, use bash control.sh uninstall to move the app and agent into a retired folder. Quit from the menu ends the session. Stop disables the login job. A local status log lives in ~/Library/Application Support/MXSwipe/service.log.

### Duplicate apps after an upgrade

If a running process comes from an upgrade or previous directory, quit that copy from its menu. Run `bash control.sh repair` to check the installed executable and LaunchAgent, preserve older copies as inactive bundles, and restart the service without recompiling. The command does not reset permissions or terminate unrelated processes. Check the running path with `pgrep -ifl mxswipe`. The active executable should be under `~/Applications/MXSwipe.app/Contents/MacOS/`. If the current process reports ACCESSIBILITY_REQUIRED, select this installed app in System Settings.

## Development

    make test
    make all
    make release

Tests exercise gesture recognition, key ordering, configuration serialization and selected sensor values. A macOS build validates linkage and the local signature. Use a real MX Vertical to verify scrolling, tap, diagonal motion, reconnect, battery, DPI and sleep/wake. The local app is not notarized. Use the signed release process below for public downloads.


Protocol references: [adjustable DPI](https://openlogi.org/hidpp/features/x2201-adjustable-dpi), [Linux HID++ driver](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-logitech-hidpp.c), [macOS shortcut discussion](https://github.com/AprilNEA/OpenLogi/issues/1653).

## Maintainer release

Use a clean main checkout on macOS with Xcode, Python 3, Ruby and authenticated GitHub CLI with write access. Set the marketing version and increase the build number in source/AppInfo.plist.in before each release. A Developer ID Application identity with its private key must be available in your login keychain. Select it with SIGN_ID (SHA-1) if more than one is present. Keep credentials on the Mac.

    security find-identity -v -p codesigning
    xcrun notarytool store-credentials MXSwipe
    make signed-dmg

Use your Apple Account, team ID and an app-specific password at the interactive prompts. Review and test build/MXSwipe.dmg locally. The signed build submits the app and disk image separately to Apple and validates both tickets. No credentials are needed by CI.

    bash tools/release.sh existing

This publishes the tested build/MXSwipe.dmg after checking its SHA-256 and source commit against releases/v1.1.0.txt, verifying the signature, ticket and Gatekeeper assessment. It tags the original build commit and publishes the matching Homebrew cask after the release. For subsequent versions, record the source commit and final DMG SHA-256 on one line in releases/vVERSION.txt, or use the fresh build option below.

    make publish

This rebuilds, signs and notarizes from source, publishes the DMG and checksum file as a GitHub Release, then commits and pushes the matching Casks/mxswipe.rb to main. If the final push fails, reconcile main and push the cask commit separately. If the release already exists, check the published checksum against the cask before retrying any Git operation. Never replace an existing release asset with a different build.
