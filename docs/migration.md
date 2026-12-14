# Moving from the LaunchAgent to the standalone app

Use this guide if you installed MXSwipe with `bash control.sh install`. A Homebrew or DMG installation already in `/Applications` can use the [normal update instructions](../README.md#updates-and-privacy).

## Preserve the old installation

1. Download the [signed DMG](https://github.com/pakhomovld/mxswipe/releases/latest/download/MXSwipe.dmg) or run the [Homebrew commands](../README.md#homebrew) through `brew trust`, then `brew fetch --cask pakhomovld/mxswipe/mxswipe`.
2. Release the top button. Quit any extra copies running from a build folder or backup. In the repository, run the following commands.

```sh
git pull --ff-only
bash control.sh retire
```

3. Save the printed `bash control.sh resume retired.…` command. The script stops the old service and moves the app and LaunchAgent into a new directory under `~/Library/Application Support/MXSwipe/`. It keeps older backups.
4. Install the [standalone app](../README.md#install) and open **only** `/Applications/MXSwipe.app`. If the old permission entries are still enabled but the new app cannot connect, [remove and re-add them](troubleshooting.md#permissions).

## Return to the saved copy

Disable **Launch at Login** and quit the standalone app. Remove it using the same method you used to install it. Run the exact resume command printed in step 3 from the repository. This restores the saved user app and LaunchAgent.

## Legacy commands

These commands manage the copy in `~/Applications`. They do not manage the Homebrew app.

| Command | Effect |
| --- | --- |
| `bash control.sh status` | Show the current LaunchAgent process and its startup messages. |
| `bash control.sh doctor` | Verify and restart the service without rebuilding. |
| `bash control.sh repair` | Check the executable path, deactivate discoverable backup bundles, and restart the service. |
| `bash control.sh stop` / `bash control.sh start` | Disable or enable the login job. |
| `bash control.sh upgrade` | Build a new local copy and preserve the existing backup. |
| `bash control.sh rollback` | Restore the installation saved in `previous`, which may be older than the retired copy. |
| `bash control.sh uninstall` | Retire the installation when there is no previous backup. |

The legacy startup log is in `~/Library/Application Support/MXSwipe/service.log`. Match messages to the current PID before interpreting old errors.
