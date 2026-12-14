# Smooth Spaces preview

The preview uses the top button of an MX Vertical paired over Bluetooth. It targets macOS 26 and 27. The Dock event formats are private and may change in a system update.

## Run from source

On the `feature/smooth-spaces` branch, quit the installed MXSwipe from the menu bar. Make sure there are at least two desktops on the display under the pointer.

```sh
make try-smooth
```

The command builds locally and runs in the foreground with the default button assignments and a threshold of 55. It does not replace the installed app or change your preferences. macOS may ask for Accessibility or Input Monitoring for the terminal. The installed app's permissions do not necessarily apply to the preview.

1. Look for **Smooth Spaces beta enabled** and **READY**. Click the top button twice to open and close Mission Control.
2. From the first desktop, hold the button and move left slowly. After a small dead zone the next desktop should follow. Return to the start and release. You should stay on the first desktop.
3. Repeat, moving farther before releasing. Expect one switch. Hold and move right to go back. Check normal scrolling between presses.
4. Try a short pause while holding. An idle drag cancels after 2.5 seconds to recover from a lost button release.

Release the button and press **Control-C** to stop. Reopen your installed app with `open /Applications/MXSwipe.app`. For a slower transition try `build/MXSwipe.app/Contents/MacOS/mxswipe smooth 90` while the installed app is closed.

## Menu and fallback

In a local GUI build, use **Smooth Spaces (Beta)**. The setting persists. It applies only when left and right map to opposite adjacent Spaces. Swapping those assignments reverses the drag. Other bindings still send shortcuts.

On other macOS versions, or if the required system interfaces are missing, the preview uses keyboard shortcuts. If starting the gesture fails, a completed swipe can still use a shortcut on release. Once a gesture starts, no extra shortcut is sent. macOS does not acknowledge visual progress, so if you see `DOCK begin` and `DOCK end` but nothing moves, switch off the beta and report the macOS version and those lines.

The event format is based on [Matt Stallone's MXSwipe](https://github.com/mstallone/mxswipe) and research by [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix). See [third-party notices](../THIRD_PARTY_NOTICES.txt).
