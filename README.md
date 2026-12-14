<h1 align="center"><img src="docs/mxswipe.svg" width="100%" alt="MXSwipe — Gestures for MX Vertical"></h1>

<p align="center">
  <strong><a href="https://github.com/pakhomovld/mxswipe/releases/latest/download/MXSwipe.dmg">Download for Mac (.dmg)</a></strong> ·
  <a href="#one-line-install">Terminal</a> ·
  <a href="#homebrew">Homebrew</a> ·
  <a href="https://github.com/pakhomovld/mxswipe/releases">Releases</a> ·
  <a href="docs/troubleshooting.md">Troubleshooting</a>
</p>

**Click the top button on your Logitech MX Vertical to open Mission Control.** Hold it and move the mouse left or right to switch desktops (Spaces).

MXSwipe runs in the macOS menu bar. It works over Bluetooth without Logi Options+ and leaves scrolling to macOS.

**Compatibility** · macOS 12 or later · Apple silicon or Intel · One MX Vertical over Bluetooth

## Install

[**Download the latest MXSwipe for Mac**](https://github.com/pakhomovld/mxswipe/releases/latest/download/MXSwipe.dmg). Open the DMG, drag **MXSwipe** into **Applications**, then open it from there. The app is signed with Developer ID and notarized by Apple.

If you already have an app called MXSwipe, [check which one it is](docs/troubleshooting.md#another-app-named-mxswipe) before replacing it.

### One-line install

Paste this into Terminal to install and open MXSwipe. No Homebrew or `sudo` required.

```sh
curl -qfsSL https://raw.githubusercontent.com/pakhomovld/mxswipe/6310551d1d58a469731310bbee68dfde7ac77efb/install.sh | bash
```

The [installer](https://github.com/pakhomovld/mxswipe/blob/6310551d1d58a469731310bbee68dfde7ac77efb/install.sh) automatically checks the download and developer signature. Existing apps stay in place.

### Homebrew

```sh
brew tap pakhomovld/mxswipe https://github.com/pakhomovld/mxswipe.git
brew trust --cask pakhomovld/mxswipe/mxswipe
brew install --cask pakhomovld/mxswipe/mxswipe
open /Applications/MXSwipe.app
```

## First launch

1. Connect your MX Vertical over Bluetooth. Quit any other utility that remaps the top button.
2. In **Setup Assistant**, allow **Accessibility** to send shortcuts and **Input Monitoring** to read mouse gestures. Select `/Applications/MXSwipe.app` in both panels.
3. Quit and reopen MXSwipe. Click the mouse icon in the menu bar and look for **MX Vertical · Bluetooth**.
4. Click the top button to open Mission Control. Create a second desktop if needed, then try a swipe.

Already granted access but still seeing **Check access**? [Replace the old permission entries](docs/troubleshooting.md#permissions).

## Try the gestures

| Top button | Default action | Classic shortcut |
| --- | --- | --- |
| Click and release | Open Mission Control | ⌃ ↑ |
| Hold and move left | Go to the next Space | ⌃ → |
| Hold and move right | Go to the previous Space | ⌃ ← |
| Hold and move up or down | Off by default | — |

Each press switches at most one Space. To reverse the swipe direction, choose **Button Actions → Swap Left and Right**.

## Swipe modes

In MXSwipe 1.2.0 or later, open **Swipe Mode** in the mouse menu. Switch modes at any time. MXSwipe remembers your choice.

- **Classic** (default) switches desktops as soon as you cross the movement threshold.
- **Smooth (Beta)** lets you drag a desktop with the mouse. Release past halfway or flick to switch. Move back to the starting point and release to cancel.

Smooth uses private Dock events on macOS 26 and 27. Availability can change with macOS updates. [Learn how to adjust the drag distance](docs/smooth-spaces.md).

## Customize

| Menu item | What you can change |
| --- | --- |
| **Button Actions** | Assign a gesture to Mission Control, App Exposé, or either neighboring Space. Choose Off to disable it. |
| **Swipe Threshold** | Set how far to move before sending a shortcut. The default is 55. In Smooth mode this is called **Shortcut Threshold**. |
| **Smooth Travel** | Start at 350. Try 300 for less hand movement or 400 for a slower drag. |
| **Sensor** | Change DPI when supported. Higher DPI can shorten the physical distance needed for a swipe. |
| **Show Battery in Menu Bar** | Show the charge next to the mouse icon when a percentage is available. |
| **Launch at Login** | Start automatically on macOS 13 or later. On macOS 12, add MXSwipe to Login Items manually. |

**Pause Gestures** stops gestures while MXSwipe keeps control of the button. Quit the app to release it.

## Updates and privacy

Choose **Check for Updates…** in the version submenu, or enable **Check GitHub Daily**. Both use GitHub's public releases API. Daily checks are off by default. MXSwipe processes gestures locally, does not record keystrokes, and sends no mouse events or preferences to GitHub.

To update, quit MXSwipe and replace the app from the [latest release](https://github.com/pakhomovld/mxswipe/releases/latest), or run `brew upgrade --cask mxswipe` for Homebrew installations. To uninstall, disable **Launch at Login**, quit MXSwipe, then move it to the Trash or run `brew uninstall --cask mxswipe`.

---

[Security](SECURITY.md) · [Privacy](PRIVACY.md) · [Build and test](CONTRIBUTING.md) · [Report a bug](https://github.com/pakhomovld/mxswipe/issues/new/choose) · [Release guide](docs/releasing.md) · [![macOS build](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml/badge.svg)](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml)
