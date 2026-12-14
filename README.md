# MXSwipe 1.0

[![macOS build](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml/badge.svg)](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml)

A macOS menu bar utility for one Logitech MX Vertical connected over Bluetooth.
The top button opens Mission Control on a short click. Hold it and move left to go to the next Space, or right to return. Scroll events stay with macOS. The menu is in Russian.

## Install or upgrade from 0.4

Designed for macOS 12+ with Xcode Command Line Tools and Python 3. The app is compiled and signed locally. No sudo or external runtime packages are required. Quit Logi Options+ and stop any foreground MXSwipe test process. The installer handles the previous MXSwipe LaunchAgent.

    git clone https://github.com/pakhomovld/mxswipe.git
    cd mxswipe
    bash control.sh install

Allow MXSwipe.app in System Settings → Privacy & Security → Accessibility and Input Monitoring. If macOS remembers an old entry after changing the local signature, remove the old MXSwipe entry and add the new app from ~/Applications. This app reads Logitech mouse reports and posts Control + arrow shortcuts. It does not record keyboard input. No networking or telemetry is used by the app.

    bash control.sh restart
    bash control.sh status

Look for the mouse symbol in the menu bar. Use “Переподключиться” after a Bluetooth issue. If a gesture does nothing, verify the matching macOS Mission Control keyboard shortcut on the display under the pointer.

## Controls

| Russian menu | Purpose |
| --- | --- |
| Порог свайпа | Sensor counts required for a swipe. Default 55. Lower values mean less movement. |
| Назначения кнопки | Configure tap, left, right, up and down independently. Vertical gestures start disabled. |
| Поменять местами ← и → | Swap horizontal assignments. |
| Сенсор | Change DPI on sensor 0. A read-back checks the result. |
| Заряд в строке меню | Show the percentage alongside the icon when available. |
| Обновить заряд и DPI | Request a fresh reading. Close and reopen the menu after the request. |
| Приостановить жесты | Suppress the assigned shortcuts until resumed. The top button remains diverted. |

Settings for gestures, threshold and battery display use NSUserDefaults. DPI is read from the device. It is not overwritten at login. Changing DPI may change the physical distance of a swipe. Some firmware reports only a battery level or no status. The utility uses HID++ 0x1B04, 0x1000, 0x1004 and 0x2201. Battery is read after connection and every five minutes when idle. Raw motion without a button notification can recover a swipe. It cannot trigger a click. Other apps that remap this button may interfere.

## Lifecycle

The installer builds and verifies the app before replacing the previous version. It saves one previous app and agent under ~/Library/Application Support/MXSwipe/previous. Keep this backup outside the repository. A new installation refuses to overwrite an existing backup. No admin account is needed.

    bash control.sh stop
    bash control.sh start
    bash control.sh rollback

Rollback restores the saved app and LaunchAgent, including 0.4 if present. If there is no earlier installation, use bash control.sh uninstall to move the app and agent into a retired folder. Quit from the menu ends the session. Stop disables the login job. A local status log lives in ~/Library/Application Support/MXSwipe/service.log.

## Development

    make test
    make all
    make release

Tests exercise gesture recognition, key ordering, configuration serialization and selected sensor values. A macOS build validates linkage and the local signature. Use a real MX Vertical to verify scrolling, tap, diagonal motion, reconnect, battery, DPI and sleep/wake. The local app is not notarized. Distribute source to other users so they can review it and build on their Mac.


Protocol references: [adjustable DPI](https://openlogi.org/hidpp/features/x2201-adjustable-dpi), [Linux HID++ driver](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-logitech-hidpp.c), [macOS shortcut discussion](https://github.com/AprilNEA/OpenLogi/issues/1653).
