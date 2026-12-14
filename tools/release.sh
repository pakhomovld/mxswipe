#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export GH_HOST=github.com
repo=pakhomovld/mxswipe
tag=v$(plutil -extract CFBundleShortVersionString raw source/AppInfo.plist.in)
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
sha=$(git rev-parse HEAD)
head=$sha
remote="https://github.com/$repo.git"
push_ref(){ git -c credential.helper= -c "credential.helper=!gh auth git-credential" push "$remote" "$1"; }
command -v gh >/dev/null || { echo 'Install GitHub CLI with brew install gh, then gh auth login.'; exit 1; }
gh auth status --hostname github.com
[ "$(git branch --show-current)" = main ] || { echo 'Switch to main first.'; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo 'Commit or stash local changes first.'; exit 1; }
[ "$(gh api "repos/$repo/commits/main" --jq .sha)" = "$sha" ] || { echo 'Release from the current main commit.'; exit 1; }
if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
    echo 'Release already exists. Bump the version first.'; exit 1
fi
remote_tag=$(git ls-remote --refs "$remote" "refs/tags/$tag")
case "${1:-build}" in
    build) bash tools/package.sh signed ;;
    existing|tested)
        record="releases/$tag.txt"
        if [ "$1" = tested ]; then record=build/MXSwipe.provenance; fi
        if [ ! -s "$record" ] || [ ! -s build/MXSwipe.dmg ]; then
            echo "Missing $record or build/MXSwipe.dmg. Run make signed-dmg successfully, then use bash tools/release.sh tested." >&2
            exit 1
        fi
        # Pin the tested artifact to the exact commit used to build it.
        read -r sha digest < "$record"
        [[ "$sha" =~ ^[a-f0-9]{40}$ && "$digest" =~ ^[a-f0-9]{64}$ ]] || exit 1
        git merge-base --is-ancestor "$sha" HEAD
        if ! git diff --quiet "$sha" HEAD -- source Makefile THIRD_PARTY_NOTICES.txt tools/package.sh tools/check-arch.sh tools/icon.m; then
            echo "Cannot publish $tag from build ${sha:0:7}. Build inputs differ or could not be verified. Run make signed-dmg successfully before retrying." >&2
            exit 1
        fi
        (cd build && printf '%s  MXSwipe.dmg\n' "$digest" | shasum -a 256 -c -)
        codesign --verify --strict --verbose build/MXSwipe.dmg
        xcrun stapler validate build/MXSwipe.dmg
        spctl --assess --type open --context context:primary-signature --verbose build/MXSwipe.dmg
        ;;
    *) echo 'Use build, tested or existing.'; exit 1 ;;
esac
(cd build && shasum -a 256 MXSwipe.dmg > SHA256SUMS)
python3 tools/cask.py build/MXSwipe.dmg > build/mxswipe.rb
ruby -c build/mxswipe.rb
[ "$(git rev-parse HEAD)" = "$head" ] && [ -z "$(git status --porcelain)" ] || exit 1
codesign --verify --strict -R='anchor apple generic and certificate leaf[subject.OU] = "XHYN5H3NUH"' build/MXSwipe.dmg
checksum=$(cat build/SHA256SUMS)
ref="refs/tags/$tag"
if ! git show-ref --verify --quiet "$ref"; then
    [ -z "$remote_tag" ] || { echo "Fetch and verify the existing tag before retrying."; exit 1; }
    git tag -s "$tag" "$sha" -m "MXSwipe $tag" -m "$checksum"
fi
[ "$(git rev-parse "$ref^{commit}")" = "$sha" ] || { echo 'Tag commit mismatch.'; exit 1; }
git verify-tag "$ref"
git for-each-ref --format='%(contents)' "$ref" | grep -Fx "$checksum" >/dev/null ||
    { echo 'Tag checksum mismatch. Preserve the original artifact.'; exit 1; }
if [ -z "$remote_tag" ]; then push_ref "$ref:$ref"; fi
[ "$(git ls-remote --refs "$remote" "$ref" | awk '{print $1}')" = "$(git rev-parse "$ref")" ] ||
    { echo 'Remote tag mismatch.'; exit 1; }
(cd build && shasum -a 256 -c SHA256SUMS)
notes=(--generate-notes)
if [ -s "releases/$tag.md" ]; then notes=(--notes-file "releases/$tag.md"); fi
gh release create "$tag" build/MXSwipe.dmg build/SHA256SUMS --repo "$repo" --verify-tag --title "MXSwipe $tag" "${notes[@]}"
# Publish the cask only once its release URL exists. Never force a branch update.
mkdir -p Casks
cp build/mxswipe.rb Casks/mxswipe.rb
git add Casks/mxswipe.rb
git commit -m "Update Homebrew cask for $tag" --only Casks/mxswipe.rb
push_ref HEAD:main
