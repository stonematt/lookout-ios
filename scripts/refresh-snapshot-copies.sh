#!/bin/sh
# Refresh the checked-in copies of Lookout's documents that the app and its tests read.
#
#   scripts/refresh-snapshot-copies.sh [path-to-lookout]
#
# Copies, from a Lookout checkout (default ../lookout beside this repo):
#   tests/golden/snapshots/  -> LookoutTests/Fixtures/golden/snapshots/  (dashboard and context goldens, events)
#   tests/golden/stations/   -> LookoutTests/Fixtures/golden/stations/   (station index goldens)
#   tests/golden/status/     -> LookoutTests/Fixtures/golden/status/     (status document goldens)
#   design-system/tokens.json -> Lookout/Resources/tokens.json           (the design tokens the app draws with)
# and, from this repo's origin/prototype/first-release branch:
#   prototype/first-release/data/*.json -> LookoutTests/Fixtures/live/   (live snapshot copies, schema v5)
#
# Tests read only these copies, never ../lookout or the network (ADR-0001, CONTRIBUTING "Tests").
# Commit each refresh on its own, and name the Lookout commit and the prototype commit it printed.
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
lookout=${1:-"$repo/../lookout"}
lookout=$(cd "$lookout" && pwd)
fixtures="$repo/LookoutTests/Fixtures"
branch=origin/prototype/first-release

# Copy into a staging directory first, so a failed copy leaves the checked-in copies untouched.
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
for dir in snapshots stations status; do
  mkdir -p "$staging/golden/$dir"
  cp -R "$lookout/tests/golden/$dir/." "$staging/golden/$dir/"
done
cp "$lookout/design-system/tokens.json" "$staging/tokens.json"

git -C "$repo" fetch --quiet origin prototype/first-release
mkdir -p "$staging/live"
for path in $(git -C "$repo" ls-tree --name-only "$branch" prototype/first-release/data/); do
  case "$path" in
    *.json) git -C "$repo" show "$branch:$path" > "$staging/live/$(basename "$path")" ;;
  esac
done
[ -f "$staging/live/stations.json" ] || { echo "no live copies on $branch" >&2; exit 1; }

for dir in snapshots stations status; do
  rm -rf "${fixtures:?}/golden/$dir"
  mkdir -p "$fixtures/golden"
  mv "$staging/golden/$dir" "$fixtures/golden/$dir"
done
rm -rf "${fixtures:?}/live"
mv "$staging/live" "$fixtures/live"
mv "$staging/tokens.json" "$repo/Lookout/Resources/tokens.json"

echo "Lookout commit:   $(git -C "$lookout" rev-parse HEAD)"
echo "Prototype commit: $(git -C "$repo" rev-parse "$branch")"
if [ -n "$(git -C "$lookout" status --porcelain -- tests/golden design-system/tokens.json)" ]; then
  echo "warning: the Lookout checkout has uncommitted changes in what was copied" >&2
fi
