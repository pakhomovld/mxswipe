# Privacy in MXSwipe

MXSwipe processes gestures on your Mac. It has no account system, advertising SDK, analytics service or automatic crash uploader.

## Permissions and input

| Permission | How MXSwipe uses it |
| --- | --- |
| Accessibility | Send Control with an arrow key for Spaces, Mission Control or App Exposé. The optional Smooth mode sends horizontal gesture events to the Dock. |
| Input Monitoring | Read button and motion reports from the Bluetooth MX Vertical through IOKit. |

These macOS permissions are broad. The app filters for a Logitech Bluetooth MX Vertical and handles its HID++ reports. It does not record typed text, inspect window contents, capture screenshots or upload mouse movements.

Pausing suppresses new gestures while the mouse stays connected. Quit the app to release the button. You can remove both permissions in System Settings.

## Local storage

- macOS user defaults hold gesture assignments, swipe mode, travel distance, sensitivity, battery display preferences and update settings. Update checks can also store the last check time and last version shown.
- Sensor settings are read from the mouse. Choosing a DPI value sends a command to the device.
- The menu app writes status and error messages to standard error. The optional troubleshooting command saves those messages in `~/Library/Logs/MXSwipe-startup.log`. Legacy installations use `~/Library/Application Support/MXSwipe/service.log`.
- Developer commands such as `run` and `watch` can print gesture directions, mouse deltas and timing. Review logs before sharing. You can delete saved diagnostic logs after quitting the app.

## Network access

**Check for Updates…** and the optional **Check GitHub Daily** query the [GitHub releases API](https://api.github.com/repos/pakhomovld/mxswipe/releases/latest). Daily checks default to off. The request identifies MXSwipe in the User-Agent. GitHub receives normal network metadata such as your IP address. The app sends no gesture history, preferences or device identifiers with the request.

Choosing **View Release** opens GitHub in your browser. The app does not download or execute updates. The separate installer and Homebrew contact GitHub to obtain release metadata and files. GitHub describes its handling of requests in its [privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement).

For security concerns, see [SECURITY.md](SECURITY.md).
