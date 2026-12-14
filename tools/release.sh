#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=pakhomovld/mxswipe
tag=v$(plutil -extract CFBundleShortVersionString raw source/AppInfo.plist.in)
sha=$(git rev-parse HEAD)
command -v gh >/dev/null || { echo 'Install GitHub CLI with brew install gh, then gh auth login.'; exit 1; }
gh auth status --hostname github.com
[ "$(git branch --show-current)" = main ] || { echo 'Switch to main first.'; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo 'Commit or stash local changes first.'; exit 1; }
[ "$(gh api "repos/$repo/commits/main" --jq .sha)" = "$sha" ] || { echo 'Release from the current main commit.'; exit 1; }
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
    echo 'Release already exists. Bump the version first.'; exit 1
fi
if [ -n "$(git ls-remote --tags https://github.com/$repo.git "refs/tags/$tag")" ]; then
    echo 'Tag already exists.'; exit 1
fi
case "${1:-build}" in
    build) bash tools/package.sh signed ;;
    existing)
        # Pin the tested artifact to the exact commit used to build it.
        read -r sha digest < "releases/$tag.txt"
        [[ "$sha" =~ ^[a-f0-9]{40}$ && "$digest" =~ ^[a-f0-9]{64}$ ]] || exit 1
        git merge-base --is-ancestor "$sha" HEAD
        git diff --exit-code "$sha" HEAD -- source Makefile tools/package.sh tools/check-arch.sh tools/icon.m
        (cd build && printf '%s  MXSwipe.dmg\n' "$digest" | shasum -a 256 -c -)
        codesign --verify --strict --verbose build/MXSwipe.dmg
        xcrun stapler validate build/MXSwipe.dmg
        spctl --assess --type open --context context:primary-signature --verbose build/MXSwipe.dmg
        ;;
    *) echo 'Use build or existing.'; exit 1 ;;
esac
(cd build && shasum -a 256 MXSwipe.dmg > SHA256SUMS)
python3 tools/cask.py build/MXSwipe.dmg > build/mxswipe.rb
ruby -c build/mxswipe.rb
gh release create "$tag" build/MXSwipe.dmg build/SHA256SUMS --repo "$repo" --target "$sha" --title "MXSwipe $tag" --generate-notes
# Publish the cask only once its release URL exists. Never force a branch update.
mkdir -p Casks
cp build/mxswipe.rb Casks/mxswipe.rb
git add Casks/mxswipe.rb
git commit -m "Update Homebrew cask for $tag" --only Casks/mxswipe.rb
git -c credential.helper= -c "credential.helper=!gh auth git-credential" push "https://github.com/$repo.git" HEAD:main
