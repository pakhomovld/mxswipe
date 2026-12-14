# Publishing a signed release

Use a clean, up-to-date checkout of `main` on macOS with Xcode, Python 3, Ruby and GitHub CLI. You need permission to publish releases and push tags and cask updates. Keep private keys and credentials on the release Mac.

## Repository safeguards

Run `bash tools/repository-security.sh status` to inspect the repository. GitHub can return 404 when immutable releases are disabled or inaccessible. An administrator can run the following once.

```sh
bash tools/repository-security.sh apply
```

This enables private vulnerability reporting and immutable **future** releases. It adds an independent main branch ruleset against deletion and force pushes. It does not require PRs, grant bypasses or replace existing rules. If an existing ruleset has the same name, verify the effective rules before proceeding. Requiring PR reviews or status checks for every push also requires routing the release cask commit through a PR.

## Signing prerequisites

1. Confirm the Developer ID Application identity and its private key are in the login keychain. Set `SIGN_ID` to the correct SHA-1 fingerprint if several identities are available. Use the interactive notary profile setup only once.

```sh
security find-identity -v -p codesigning
xcrun notarytool store-credentials MXSwipe
```

2. Configure a [Git signing key](https://docs.github.com/en/authentication/managing-commit-signature-verification/telling-git-about-your-signing-key) separately from Developer ID. Both `git tag -s` and `git verify-tag` must work locally. For SSH signing, configure `gpg.ssh.allowedSignersFile` with the trusted public key and register that public key as a signing key on GitHub. Never upload the private key.
3. Set the three-part marketing version and increase the build number in [AppInfo.plist.in](../source/AppInfo.plist.in). Add user-facing release notes in `releases/vVERSION.md` (for example, [v1.2.0](../releases/v1.2.0.md)). The publisher uses generated notes if the file is missing or empty. Commit and push changes. Review macOS build and CodeQL results before publishing.

## Build once and test

```sh
make signed-dmg
```

The build checks the app signing identity, notarizes the app and disk image, staples both tickets and records the source commit and final image SHA-256 in `build/MXSwipe.provenance`. Keep that file with `build/MXSwipe.dmg` until publication. Test the app on a Mac before continuing. Check clicks, [both swipe modes](smooth-spaces.md#test-a-swipe), scrolling, pause/resume during a press, sleep/wake and reconnect.

## Publish

```sh
bash tools/release.sh tested
```

This verifies the source, checksum, signature, notarization ticket and Gatekeeper assessment. It signs a Git tag containing the DMG checksum, verifies the tag locally, and checks that the remote tag matches. It publishes the DMG and SHA256SUMS, then pushes the generated Homebrew cask. Never move a published tag or replace a release asset.

For a previously recorded build use `bash tools/release.sh existing` with the source commit and SHA-256 on one line in `releases/vVERSION.txt`. See [the 1.1.0 record](../releases/v1.1.0.txt). The alternative `make publish` builds a fresh image. Use `tested` to preserve the exact reviewed bytes.

If tagging or uploading fails, retain the original image, provenance and local tag. Resolve the signing or network issue and retry `tested`. If a release already exists, inspect its assets before proceeding. If only the final push failed, reconcile the branch and push the cask commit separately.

## Verify distribution

Check the two public assets and compare the digest with [the cask](../Casks/mxswipe.rb). For immutable releases, use `gh release verify TAG` and `gh release verify-asset TAG build/MXSwipe.dmg` with the actual tag. Test the standalone and Homebrew paths on separate clean Macs.

The README pins the shell code to a commit. When updating [install.sh](../install.sh), publish and review the installer commit first. Then update both README links to its full SHA and update the expected commit and script digest in [the documentation check](../tools/check-docs.py).
