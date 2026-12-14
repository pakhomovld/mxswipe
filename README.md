<h1 align="center"><img src="docs/mxswipe.svg" width="100%" alt="MXSwipe — Gestures for MX Vertical"></h1>

<p align="center">
  <strong><a href="https://github.com/pakhomovld/mxswipe/releases/latest/download/MXSwipe.dmg">Download for Mac</a></strong> ·
  <a href="#homebrew">Homebrew</a> ·
  <a href="https://github.com/pakhomovld/mxswipe/releases">Releases</a> ·
  <a href="docs/troubleshooting.md">Troubleshooting</a>
</p>

**MXSwipe** turns the top button on your Logitech MX Vertical into a shortcut for Mission Control and switching desktops. It runs in the macOS menu bar and leaves scrolling to macOS. No Logi Options+ required.

**Compatibility** · macOS 12 or later · Apple silicon and Intel · One MX Vertical over Bluetooth

## Install

Choose one method. If you installed an earlier version with `control.sh`, [migrate the old installation](docs/migration.md) first.

### One-line install

```sh
curl -qfsSL https://raw.githubusercontent.com/pakhomovld/mxswipe/5eff510fdb907cea8f395d2b7900e5e90605744c/install.sh | bash
```

[Review the pinned installer](https://github.com/pakhomovld/mxswipe/blob/5eff510fdb907cea8f395d2b7900e5e90605744c/install.sh) before running it. It checks the DMG checksum, signing identity and Gatekeeper assessment, installs into `/Applications`, then opens MXSwipe. It requires write access to that folder and leaves existing installations untouched. No Homebrew or `sudo` required.

### Download the app

1. Open [MXSwipe.dmg](https://github.com/pakhomovld/mxswipe/releases/latest/download/MXSwipe.dmg) and drag **MXSwipe** into **Applications**.
2. Eject the disk image and open **MXSwipe** from **Applications**.

The universal app and disk image are signed with Developer ID and notarized by Apple.

### Homebrew

This repository doubles as a Homebrew tap. Review the [cask](Casks/mxswipe.rb) before [trusting it](https://docs.brew.sh/Tap-Trust). The trust command grants access to MXSwipe alone.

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

| Top button | Default action | macOS shortcut |
| --- | --- | --- |
| Click and release | Open Mission Control | ⌃ ↑ |
| Hold and move left | Go to the next Space | ⌃ → |
| Hold and move right | Go to the previous Space | ⌃ ← |
| Hold and move up or down | Off by default | — |

The desktops move with your hand. To reverse that direction, choose **Button Actions → Swap Left and Right**.

## Customize

| Menu item | What you can change |
| --- | --- |
| **Button Actions** | Assign a gesture to Mission Control, App Exposé, or either neighboring Space. Choose Off to disable it. |
| **Swipe Threshold** | Start at 55. Lower it for shorter movements or raise it to avoid accidental swipes. |
| **Sensor** | Change DPI when supported. Higher DPI can shorten the physical distance needed for a swipe. |
| **Show Battery in Menu Bar** | Show the charge next to the mouse icon when a percentage is available. |
| **Launch at Login** | Start automatically on macOS 13 or later. On macOS 12, add MXSwipe to Login Items manually. |

**Pause Gestures** stops shortcuts while MXSwipe keeps control of the button. Quit the app to release it.

## Updates and privacy

Choose **Check for Updates…** in the version submenu, or enable **Check GitHub Daily**. Both use GitHub's public releases API. Daily checks are off by default. MXSwipe processes gestures locally, does not record keystrokes, and sends no mouse events or preferences to GitHub.

To update, quit MXSwipe and replace the app from the [latest release](https://github.com/pakhomovld/mxswipe/releases/latest), or run `brew upgrade --cask mxswipe` for Homebrew installations. To uninstall, disable **Launch at Login**, quit MXSwipe, then move it to the Trash or run `brew uninstall --cask mxswipe`.

---

[Security](SECURITY.md) · [Privacy](PRIVACY.md) · [Build and test](CONTRIBUTING.md) · [Report a bug](https://github.com/pakhomovld/mxswipe/issues/new/choose) · [Release guide](docs/releasing.md) · [![macOS build](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml/badge.svg)](https://github.com/pakhomovld/mxswipe/actions/workflows/macos.yml)
