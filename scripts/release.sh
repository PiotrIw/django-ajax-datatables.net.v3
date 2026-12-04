#!/usr/bin/env bash
# `make release`: check that main is ready to release, then tag it
# v<__version__> and push the tag. The tag push triggers
# .github/workflows/release.yml, which builds the package and creates the
# GitHub release. Bump __version__ and add the CHANGELOG.rst entry in the
# release PR first.
#
# Set RELEASE_CONFIRM=yes to skip the confirmation prompt.
set -euo pipefail

die() { echo "release: $*" >&2; exit 1; }

version=$(sed -n "s/^__version__ = ['\"]\([^'\"]*\)['\"]$/\1/p" ajax_datatable/__init__.py)
[ -n "$version" ] || die "could not read __version__ from ajax_datatable/__init__.py"
tag="v$version"

[ "$(git branch --show-current)" = main ] || die "not on main"
[ -z "$(git status --porcelain)" ] || die "working tree has uncommitted changes"
git fetch -q origin main --tags
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] \
    || die "local main differs from origin/main; pull or push first"
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    die "tag $tag already exists; bump __version__ in ajax_datatable/__init__.py first"
fi
grep -qx "$tag" CHANGELOG.rst || die "CHANGELOG.rst has no $tag section"

sha=$(git rev-parse HEAD)
ci=$(gh run list --commit "$sha" --workflow main.yml --event push \
        --json status,conclusion -q '.[0] | "\(.status) \(.conclusion)"')
[ "$ci" = "completed success" ] \
    || die "CI on ${sha:0:7} is not green (got: ${ci:-no run yet}); wait for it or fix it"

echo "Ready: $tag at ${sha:0:7} ($(git log -1 --format=%s))"
if [ "${RELEASE_CONFIRM:-}" != yes ]; then
    read -r -p "Push tag $tag? This publishes the release. [y/N] " answer
    [ "$answer" = y ] || die "aborted"
fi

git tag "$tag"
git push origin "$tag"
echo "Pushed $tag. The release workflow is building it:"
echo "  $(gh repo view --json url -q .url)/actions/workflows/release.yml"
