# Contributing to MXSwipe

For a bug report, include the macOS and MXSwipe versions, installation method, connection type, and the shortest sequence that reproduces the problem. [Troubleshooting](docs/troubleshooting.md) explains how to collect startup messages. Redact personal paths and unrelated app content.

## Build locally

Use macOS 12 or later, Xcode Command Line Tools and Python 3. From the repository root, run the targets you need.

| Command | Result |
| --- | --- |
| `make test` | Run the C tests and check LaunchAgent serialization. |
| `make all` | Build and ad-hoc sign `build/MXSwipe.app` for your Mac. |
| `make try-menu` | [Compare Classic and Smooth](docs/smooth-spaces.md#test-a-local-build) in a local build. |
| `make dmg` | Test and package a universal `build/MXSwipe-local.dmg` for local use. |

Quit the installed app before testing a development build. Both use the same bundle ID. Changing the signature can require granting permissions again. Keep the [signed release process](docs/releasing.md) separate from local testing.

## Where to start

- [Mouse engine](source/mxswipe.c) handles Bluetooth discovery, HID++ requests, gesture recognition, and the shortcut queue.
- [Smooth Spaces](source/smoothing.h) filters mouse movement. [Dock events](source/dock.m) drive the interactive transition on supported systems.
- [Menu](source/menu.m) manages AppKit, preferences, login items, and optional update checks.
- [Shared state](source/mx.h) connects the menu and engine. [Gesture tests](source/tests.h) exercise input sequences without a mouse.
- [Packaging](tools/package.sh) builds the app and DMG. [Cask generation](tools/cask.py) supplies release metadata to Homebrew and the [shell installer](install.sh).

The top button uses control ID `0x00FD` on HID++ feature `0x1B04`. Battery status uses `0x1000` or `0x1004`. Sensor resolution uses `0x2201`. A swipe recovered from motion alone must never produce a tap.

## Before opening a pull request

Keep each change focused. Explain the behavior before and after, add a regression test when possible, and list what you tested. For UI changes, include a cropped screenshot without personal information.

For hardware changes, test a short click, both swipe directions, diagonal movement, scrolling, reconnect, and sleep/wake. Check battery and DPI if those paths changed. Identify any checks you could not run.

## Protocol references

- [Adjustable DPI](https://openlogi.org/hidpp/features/x2201-adjustable-dpi)
- [Linux HID++ driver](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-logitech-hidpp.c)
- [macOS shortcut discussion](https://github.com/AprilNEA/OpenLogi/issues/1653)
