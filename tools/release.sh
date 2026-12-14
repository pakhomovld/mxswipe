#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=pakhomovld/mxswipe
tag=v$(plutil -extract CFBundleShortVersionString raw source/AppInfo.plist.in)
sha=$(git rev-parse HEAD)
gh auth status --hostname github.com
[ -z "$(git status --porcelain)" ] || { echo 'Commit or stash local changes first.'; exit 1; }
[ "$(gh api "repos/$repo/commits/main" --jq .sha)" = "$sha" ] || { echo 'Release from the current main commit.'; exit 1; }
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
    echo 'Release already exists. Bump the version first.'; exit 1
fi
if [ -n "$(git ls-remote --tags https://github.com/$repo.git "refs/tags/$tag")" ]; then
    echo 'Tag already exists.'; exit 1
fi
bash tools/package.sh signed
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
