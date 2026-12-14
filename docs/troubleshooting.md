# Troubleshooting MXSwipe

Start with the first line of the mouse menu. These steps apply to the app installed in `/Applications` by Homebrew or from the DMG. For the old LaunchAgent, see [Migration](migration.md).

## Another app named MXSwipe

Two macOS apps use the same filename. This one supports the **MX Vertical over Bluetooth**. The [MX Master 4 app](https://github.com/mstallone/mxswipe) uses the Sense Panel and a Logi Bolt receiver.

- If you installed this project with Homebrew, use `brew upgrade --cask mxswipe`. If you used `control.sh`, follow [Migration](migration.md).
- If the existing app is for the MX Master 4, quit it and move it out of Applications before installing this one. Keep it until you know which copy you want.
- Unsure which copy is in Applications? Run this read-only command in Terminal.

```sh
plutil -extract CFBundleIdentifier raw /Applications/MXSwipe.app/Contents/Info.plist
```

This project's bundle ID is `local.mxswipe.app`. The MX Master 4 project's ID is `com.mattstallone.mxmasterinput`. A bundle ID identifies the project. To verify the developer signature, see [Security](../SECURITY.md).

## Permissions

**Allow Accessibility Access**, **Check Input Monitoring**, or **Check access** can appear after changing from a local build to the signed release. A switch may still be on for a previous copy.

1. Quit MXSwipe from its menu. Open System Settings and find the Accessibility permission list under Privacy & Security. Some versions call this **Device Control and Data Access**.
2. Select the old MXSwipe entry and remove it with **−**. Click **+**, press **⌘⇧G**, and enter `/Applications/MXSwipe.app`. Enable the new entry.
3. Repeat for **Input Monitoring**. Only change entries for MXSwipe.
4. Reopen the installed app. To review access again, choose **macOS Permissions → Setup Assistant**.

## Looking for MX Vertical

- Wake the mouse and check that it is paired over Bluetooth. USB cables and receivers are outside the current device filter.
- Release the top button and choose **Reconnect**. If another utility controls the button, quit that utility before reconnecting.
- If the button behaves differently after an unexpected exit, turn the mouse off and back on.

## Connected but gestures do nothing

1. If the menu says **Gestures Paused**, choose **Resume Gestures**.
2. Test **Control + Up Arrow** on the keyboard. For horizontal swipes, create a second desktop and test **Control + Left Arrow** and **Control + Right Arrow** away from the corresponding edge.
3. If a shortcut fails on the keyboard, check **Keyboard → Keyboard Shortcuts → Mission Control**. Test on the display under the pointer.
4. Check **Button Actions**. To use the defaults again, choose **Restore Default Gestures**. In Classic, lower **Swipe Threshold** if short movements are missed.

## Smooth mode

- If **Swipe Mode** is missing, check that you opened MXSwipe 1.2.0 or later. **Smooth unavailable** means the app could not use the required Dock interfaces. Use **Classic** on that Mac.
- If a desktop switches immediately, check **Swipe Mode** and assign opposite neighboring Spaces to the two horizontal directions under **Button Actions**.
- If short drags snap back, try **Smooth Travel → 300**. If the desktop moves too quickly, try **400**. **Shortcut Threshold** only affects shortcut actions.

See [Smooth Spaces](smooth-spaces.md) for a quick test of both modes.

## Battery or DPI unavailable

Choose **Refresh Battery and DPI**, then close and reopen the menu. Battery readings also refresh every five minutes while idle. Some devices report a charge level instead of a percentage. If a DPI change cannot be verified, refresh before trying another value.

## Collect a startup log

Quit MXSwipe first. In Terminal, run the following in zsh or fish.

```sh
open --stderr "$HOME/Library/Logs/MXSwipe-startup.log" /Applications/MXSwipe.app
sleep 5
pgrep -ifl mxswipe
tail -n 15 "$HOME/Library/Logs/MXSwipe-startup.log"
```

Match the number in `MXSwipe[PID]` to the running process. Its path should start with `/Applications/MXSwipe.app/`. If another copy is running, quit it before trying again.

| Log entry | Next step |
| --- | --- |
| `ACCESSIBILITY_REQUIRED` or `CHECK_INPUT_MONITORING` | [Review permissions](#permissions). |
| `BLUETOOTH_MOUSE_NOT_FOUND` | Check the Bluetooth connection and device model. |
| `HIDPP_BUTTON_READ_FAILED` or `HIDPP_BUTTON_SETUP_FAILED` | Quit other mouse utilities, then reconnect. |
| `READY` | The mouse is connected. Test the keyboard shortcuts and button assignments. |

If the issue persists, [open a bug report](https://github.com/pakhomovld/mxswipe/issues/new/choose). Include only the relevant lines. Remove usernames, personal paths, and unrelated window contents.
