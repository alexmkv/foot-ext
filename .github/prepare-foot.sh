#!/usr/bin/env bash
# Run only in disposable, full checkouts of the fork's master.
set -euo pipefail

git fetch --quiet --no-tags https://codeberg.org/dnkl/foot.git \
  'refs/tags/*:refs/foot/tags/*'

# Original tags keep their annotated objects. Refuse upstream retagging.
versions=$(git for-each-ref --sort=version:refname --format='%(refname:strip=3)' refs/foot/tags |
  grep -E '^[0-9]+\.[0-9]+\.[0-9]+$')
base=
target=
while read -r version; do
  source_ref="refs/foot/tags/$version"
  mirror="refs/tags/upstream/$version"
  if git show-ref --verify --quiet "$mirror"; then
    if [[ $(git rev-parse "$mirror") != "$(git rev-parse "$source_ref")" ]]; then
      echo "Upstream tag $version changed. Review it manually." >&2
      exit 1
    fi
    if git merge-base --is-ancestor "$mirror^{commit}" HEAD; then
      base=$version
    fi
  fi
  target=$version
done <<< "$versions"

: "${base:?No mirrored upstream release found in master history}"
if [[ $base == "$target" ]]; then
  echo "Already based on Foot $base"
  exit 0
fi
if git show-ref --verify --quiet "refs/tags/$target"; then
  echo "Refusing to replace published release $target" >&2
  exit 1
fi

old="refs/tags/upstream/$base"
new="refs/foot/tags/$target"
git merge-base --is-ancestor "$old^{commit}" "$new^{commit}" || {
  echo "Foot $target does not descend from $base. Review the release history." >&2
  exit 1
}
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git rebase --rebase-merges --reapply-cherry-picks --empty=stop --onto "$new^{commit}" "$old^{commit}"
git tag -a "$target" -m "Foot $target with Kitty graphics and Vim mode"
{
  echo "version=$target"
  echo "source=$(git rev-parse "$new")"
  echo "tree=$(git rev-parse HEAD^{tree})"
} >> "$GITHUB_OUTPUT"
