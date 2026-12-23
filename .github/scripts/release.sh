#!/usr/bin/env bash
# Tags every first-parent commit on the current branch that comes after the last
# version tag, in order, and publishes a GitHub release for each (docs/versioning.md).
# The bump comes from the semver label of the pull request the commit belongs to:
# semver:minor bumps the minor version, anything else the patch version.
# With no version tag yet, tags only HEAD, as FIRST_VERSION.
#
# Needs: git with the full history and tags, gh with GH_TOKEN, GITHUB_REPOSITORY.
# DRY_RUN=1 prints the versions without creating anything.

set -euo pipefail

FIRST_VERSION=v0.1.0
repo="${GITHUB_REPOSITORY:?}"

last_tag=$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --merged HEAD --sort=-v:refname | head -n 1)
if [ -z "$last_tag" ]; then
    commits=$(git rev-parse HEAD)
else
    commits=$(git rev-list --first-parent --reverse "${last_tag}..HEAD")
fi
if [ -z "$commits" ]; then
    echo "HEAD is already tagged as ${last_tag}"
    exit 0
fi

prev="$last_tag"
for sha in $commits; do
    # The merged pull request this commit belongs to (merge or squash commit)
    pr=$(gh api "repos/${repo}/commits/${sha}/pulls" \
        --jq '[.[] | select(.merged_at != null)][0] // empty | "\(.number) \([.labels[].name | select(startswith("semver:"))] | join(","))"')
    pr_number="${pr%% *}"
    label="${pr#* }"
    [ "$label" = "$pr" ] && label=""

    if [ -z "$prev" ]; then
        next="$FIRST_VERSION"
        reason="first version"
    else
        IFS=. read -r major minor patch <<< "${prev#v}"
        case "$label" in
            semver:minor) next="v${major}.$((minor + 1)).0" ;;
            *) next="v${major}.${minor}.$((patch + 1))" ;;
        esac
        if [ -n "$pr_number" ]; then
            reason="#${pr_number}, ${label:-no semver label, patch by default}"
        else
            reason="no pull request, patch by default"
        fi
    fi

    echo "${sha:0:10} -> ${next} (${reason})"
    if [ "${DRY_RUN:-0}" != 1 ]; then
        args=(--target "$sha" --title "$next" --generate-notes --notes "Bump: ${reason}.")
        [ -n "$prev" ] && args+=(--notes-start-tag "$prev")
        gh release create "$next" --repo "$repo" "${args[@]}"
    fi
    prev="$next"
done
