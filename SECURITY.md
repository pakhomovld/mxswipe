# MXSwipe security policy

## Reporting a security issue

Use **Security → Report a vulnerability** on [GitHub](https://github.com/pakhomovld/mxswipe/security/advisories/new) when available. If the private form is unavailable, [open a public issue](https://github.com/pakhomovld/mxswipe/issues/new) asking for a private contact channel. Leave all technical details out of that public issue.

In the private report, include the affected version, installation method, macOS version, expected behavior, observed impact and a minimal reproduction. Redact names, local paths and unrelated logs. Never attach credentials, private keys, account data or full input recordings.

## Scope

Reports about the latest public release, the shell installer, Homebrew cask, release tooling and the legacy migration path are welcome. Note the commit if you tested a development build. See [Privacy](PRIVACY.md) for the permissions the app uses.

## Verifying a download

Get the DMG and SHA256SUMS from the same [release](https://github.com/pakhomovld/mxswipe/releases). With both files in the current directory, run the following on macOS.

```sh
shasum -a 256 -c SHA256SUMS
codesign --verify --strict -R='anchor apple generic and certificate leaf[subject.OU] = "XHYN5H3NUH"' MXSwipe.dmg
spctl --assess --type open --context context:primary-signature --verbose MXSwipe.dmg
```

The checksum detects a mismatch. The signature check separately verifies the signing team. The installed app must also have the bundle identifier `local.mxswipe.app`.

```sh
codesign --verify --deep --strict --all-architectures -R='anchor apple generic and identifier "local.mxswipe.app" and certificate leaf[subject.OU] = "XHYN5H3NUH"' /Applications/MXSwipe.app
spctl --assess --type execute --verbose /Applications/MXSwipe.app
```

If verification fails, stop and report the error. Keep Gatekeeper enabled. Locally compiled development builds use an ad-hoc signature and will not pass the release identity check.

## Trust boundaries

- The README pins the shell installer to a commit. It still reads the current version and digest from the public cask as data. Review the pinned script before running it. Use the DMG if you prefer to avoid executing shell code.
- Homebrew evaluates Ruby from a trusted tap. Grant trust only to the MXSwipe cask if you choose this method.
- Bluetooth vendor and product matching selects compatible devices. Only pair mice you trust.
- Local backups can contain ad-hoc builds. Signature consistency alone does not establish their origin. Restore only backups you created and control.
