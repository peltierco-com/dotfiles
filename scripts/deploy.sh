#!/usr/bin/env bash
# nix run .#deploy -- [-b <branch>] [switch|boot|test] all|<name>...
# With names: deploys this checkout, or <branch> from GitHub with -b.
# With all: deploys every host from GitHub's deploy branch (or <branch>), never this checkout.
# Each host builds its own system, so it pulls from the cache. Reaches hosts as root@<name>.
repo=https://github.com/peltierco-com/fleet.git
export NIX_SSHOPTS="-o ConnectTimeout=5"   # skip hosts that are off instead of hanging
branch=""
if [ "${1:-}" = -b ]; then branch=${2:?usage: -b <branch>}; shift 2; fi
action=switch
case ${1:-} in switch|boot|test) action=$1; shift ;; esac
if [ $# -eq 0 ]; then echo "usage: deploy [-b <branch>] [switch|boot|test] all|<name>..." >&2; exit 1; fi
for arg in "$@"; do   # a misplaced option must not deploy the hosts before it
  case $arg in
    switch|boot|test|-*) echo "$arg must come before the host names." >&2; exit 1 ;;
    all) if [ $# -gt 1 ]; then echo "Use either all or host names." >&2; exit 1; fi ;;
  esac
done
if [ "$*" = all ]; then branch=${branch:-deploy}; fi

if [ -n "$branch" ]; then
  rev=$(git ls-remote "$repo" "refs/heads/$branch" | cut -f1)
  if [ -z "$rev" ]; then echo "No branch $branch on GitHub." >&2; exit 1; fi
  flake="github:peltierco-com/fleet/$rev"   # pinned, so every host gets the same commit
  echo "Deploying $branch at ${rev:0:8}"
  if [ "$branch" = deploy ]; then   # only a warning: main may have a commit that fails to build
    main=$(git ls-remote "$repo" refs/heads/main | cut -f1) || main=$rev
    if [ "$main" != "$rev" ]; then
      echo "Warning: main is at ${main:0:8}, which isn't on deploy yet. Run nix run .#build on main to move it." >&2
    fi
  fi
else
  flake=.
  if ! git diff --quiet HEAD; then echo "Uncommitted changes: hosts will report a dirty revision." >&2; fi
fi
if [ "$*" = all ]; then   # every host on that branch
  if ! hosts=$(nix eval --json "$flake#nixosConfigurations" --apply builtins.attrNames | jq -r '.[]') || [ -z "$hosts" ]; then
    echo "Could not list the hosts in $flake; nothing deployed." >&2; exit 1
  fi
  mapfile -t names <<< "$hosts"
  set -- "${names[@]}"
fi

failed=()
for name in "$@"; do
  echo "== $name"
  nixos-rebuild "$action" --flake "$flake#$name" --target-host "root@$name" --build-host "root@$name" || failed+=("$name")
done
if [ ${#failed[@]} -gt 0 ]; then echo "Failed: ${failed[*]}" >&2; exit 1; fi
