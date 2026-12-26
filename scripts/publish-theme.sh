#!/usr/bin/env bash
# Publish only the validated main commit. Never push a change to main.
set -euo pipefail

[[ "$GITHUB_REF" == "refs/heads/main" ]]
[[ "$(git rev-parse HEAD)" == "$GITHUB_SHA" ]]
[[ "$(git ls-remote origin refs/heads/main | cut -f1)" == "$GITHUB_SHA" ]] || {
    echo "::error::This run is no longer the current main commit."
    exit 1
}
version="$(python3 scripts/package-theme.py --next-version)"
tag="v$version"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
asset="$work/cupcake-content-theme.zip"
python3 scripts/package-theme.py --version "$version" --output "$asset"

# A retry of the same commit must use the same tag and byte-identical package.
if gh release view "$tag" --repo "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
    [[ "$(git rev-list -n1 "refs/tags/$tag")" == "$GITHUB_SHA" ]] || {
        echo "::error::Existing release belongs to a different commit."
        exit 1
    }
    mkdir "$work/existing"
    gh release download "$tag" --repo "$GITHUB_REPOSITORY" \
        --pattern 'cupcake-content-theme.zip' --dir "$work/existing"
    cmp "$asset" "$work/existing/cupcake-content-theme.zip" || {
        echo "::error::Existing release asset differs; refusing to overwrite it."
        exit 1
    }
else
    if git show-ref --verify --quiet "refs/tags/$tag"; then
        [[ "$(git rev-list -n1 "refs/tags/$tag")" == "$GITHUB_SHA" ]]
    fi
    gh release create "$tag" "$asset" --repo "$GITHUB_REPOSITORY" \
        --target "$GITHUB_SHA" --title "Cupcake Content $tag" --generate-notes
fi
git fetch origin "refs/tags/$tag:refs/tags/$tag"
[[ "$(git rev-list -n1 "refs/tags/$tag")" == "$GITHUB_SHA" ]]
echo "version=$version" >> "$GITHUB_OUTPUT"
echo "sha256=$(sha256sum "$asset" | cut -d ' ' -f1)" >> "$GITHUB_OUTPUT"
echo "Published/reused $tag (install the release asset, not the source archive)." >> "$GITHUB_STEP_SUMMARY"
