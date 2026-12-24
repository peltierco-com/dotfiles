#!/usr/bin/env bash
# nix run .#build
# Builds every host from this checkout and pushes the results to the Attic cache.
# If the checkout is exactly GitHub's main, then moves the deploy branch to it: nix run .#deploy deploys that commit.
# Needs a login to the cache (attic login, see the README) and, for deploy, push access to GitHub.
if [ $# -ne 0 ]; then echo "usage: build" >&2; exit 1; fi
if ! attic cache info fleet > /dev/null; then   # check now, not after a long build
  echo "Can't reach the fleet cache. On the LAN or tailnet? Logged in (see Binary cache in the README)?" >&2; exit 1
fi
rev=$(git rev-parse HEAD)
dirty=""
if ! git diff --quiet HEAD; then dirty=1; fi

checks=.#checks.x86_64-linux
hosts=$(nix eval --json "$checks" --apply builtins.attrNames | jq -r '.[]')
if [ -z "$hosts" ]; then echo "No hosts to build." >&2; exit 1; fi
mapfile -t names <<< "$hosts"
echo "Building ${names[*]} at ${rev:0:8}${dirty:+ with uncommitted changes}"
# --keep-going: one broken host doesn't hide problems in the others
built=$(nix build --keep-going --no-link --print-out-paths --print-build-logs "${names[@]/#/$checks.}")
mapfile -t paths <<< "$built"
attic push fleet "${paths[@]}"

# every host built and is cached
main=$(git ls-remote origin refs/heads/main | cut -f1)
if [ -n "$dirty" ] || [ "$rev" != "$main" ]; then
  echo "Built and cached. Not moving deploy: this checkout isn't GitHub's main (${main:0:8})."
  exit 0
fi
git push origin "$rev:refs/heads/deploy"   # not forced, so it only ever moves forward
echo "deploy is at ${rev:0:8}"
