# Publishing a signed release

Use a clean, up-to-date `main` checkout on macOS. You need Xcode, Python 3, Ruby, write access through GitHub CLI, and a Developer ID Application signing identity with its private key. Keep signing credentials in the macOS keychain.

## Prepare the build

1. Set the three-part marketing version and increase the build number in [AppInfo.plist.in](../source/AppInfo.plist.in). Commit and push the changes.
2. Confirm the signing identity. If several match, export `SIGN_ID` with the intended SHA-1 fingerprint. Set up the notary profile once using the interactive prompts.

```sh
security find-identity -v -p codesigning
xcrun notarytool store-credentials MXSwipe
```

3. Run `make signed-dmg`. The script signs and notarizes the app and disk image, staples the tickets, and checks Gatekeeper acceptance. Test `build/MXSwipe.dmg` on a Mac before publishing.

## Publish the tested artifact

Record the **build commit** and final SHA-256 in `releases/vVERSION.txt`, separated by one space. See [the 1.1.0 record](../releases/v1.1.0.txt). Commit and push the record without changing the build inputs.

```sh
bash tools/release.sh existing
```

This checks the recorded hash, source ancestry, build inputs, signature, ticket, and Gatekeeper assessment. It tags the recorded commit and uploads the DMG and checksum file to GitHub Releases. The script then commits and pushes the generated cask to `main`. The shell installer reads that cask as data and verifies the expected signing team and bundle ID.

Alternatively, `make publish` builds and notarizes a fresh image before publishing. Its digest can differ from the locally tested file.

## Verify distribution

Check both release assets and compare the published checksum with [the cask](../Casks/mxswipe.rb). Test Homebrew and [the installer](../install.sh) on clean Macs. Verify that a second install leaves the first copy untouched.

If only the final push fails, reconcile the branch and push the cask commit separately. Do not replace a published asset with a different build under the same tag.
