# Smooth Spaces preview

The preview targets the MX Vertical over Bluetooth on macOS 26 and 27. The Dock event formats are private and may change in a system update. Classic is the default and works without these interfaces.

## Compare modes

Quit the installed MXSwipe from the menu bar. On the `feature/smooth-spaces` branch run the following in Terminal.

```sh
make try-menu
```

Open the mouse menu and choose **Swipe Mode**. You can switch modes without restarting. The preview runs from the build directory and shares preferences with the installed copy. It does not replace that copy. If prompted, macOS may require Accessibility and Input Monitoring for the terminal or local build.

| Mode | How it works | Adjustment |
| --- | --- | --- |
| Classic | Sends one Control-arrow shortcut when you cross the threshold. | Swipe Threshold starts at 55. |
| Smooth (Beta) | Follows a horizontal drag until you release the top button. | Smooth Travel starts at 350. Try 300 for shorter movements or 400 for more control. |

Smooth Travel sets the raw movement needed for about 56% of a desktop. A slow drag commits at halfway. A fast flick can complete sooner. Returning to the start or reversing decisively cancels the transition. The output worker smooths uneven mouse reports and sends position changes at up to 120 Hz while moving. The display and Dock determine the visible frame rate.

The two settings are independent. Smooth applies to left and right gestures mapped to opposite adjacent Spaces. Swapping the bindings reverses the drag. Other bindings still use the shortcut threshold. Clicking without moving still uses the click assignment.

## Test a swipe

1. Start on the first of at least two desktops on the display under the pointer. Hold the top button and move left slowly. Move back and release. You should stay on the first desktop.
2. Drag left past halfway, then release. Expect one switch. Flick right to go back.
3. Try a brief pause while dragging. An idle drag cancels after 2.5 seconds to recover from a missing button release.
4. Switch back to Classic. Confirm the desktop switches before you release. Check scrolling and a click in both modes.

Quit the preview from its menu, then run `open /Applications/MXSwipe.app` to return to the installed version.

## Terminal only

With the menu app closed, run one command at a time. These foreground tests use default bindings and do not save settings.

```sh
make try-smooth
```

For a longer drag, run `build/MXSwipe.app/Contents/MacOS/mxswipe smooth 400`. For a comparison, run `make try-classic`. Release the button and press **Control-C** once to exit. Wait for the shell prompt while the mouse button is restored.

If the required interfaces are unavailable, Smooth uses shortcuts. If a gesture fails to start, a completed swipe can still use a shortcut on release. Once a gesture starts, no extra shortcut is sent. The CLI prints movement targets and release decisions. macOS does not acknowledge visual progress. If nothing moves, use Classic and report the macOS version and the relevant gesture lines.

The event format is based on [Matt Stallone's MXSwipe](https://github.com/mstallone/mxswipe) and research by [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix). See [third-party notices](../THIRD_PARTY_NOTICES.txt).
