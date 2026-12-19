#!/usr/bin/env bash
# nix run .#deploy -- [-b <branch>] [switch|boot|test] [name...]
# With names: deploys this checkout, or <branch> from GitHub with -b.
# Without names: deploys every host from GitHub's deploy branch (or <branch>), never this checkout,
# after you type yes.
# Each host builds its own system, so it pulls from the cache. Reaches hosts as root@<name>.
repo=https://github.com/peltierco-com/dotfiles.git
export NIX_SSHOPTS="-o ConnectTimeout=5"   # skip hosts that are off instead of hanging
branch=""
if [ "${1:-}" = -b ]; then branch=${2:?usage: -b <branch>}; shift 2; fi
action=switch
case ${1:-} in switch|boot|test) action=$1; shift ;; esac
if [ $# -eq 0 ]; then branch=${branch:-deploy}; fi

if [ -n "$branch" ]; then
  rev=$(git ls-remote "$repo" "refs/heads/$branch" | cut -f1)
  if [ -z "$rev" ]; then echo "No branch $branch on GitHub." >&2; exit 1; fi
  flake="github:peltierco-com/dotfiles/$rev"   # pinned, so every host gets the same commit
  echo "Deploying $branch at ${rev:0:8}"
else
  flake=.
  if ! git diff --quiet HEAD; then echo "Uncommitted changes: hosts will report a dirty revision." >&2; fi
fi
if [ $# -eq 0 ]; then   # every host on that branch
  mapfile -t names < <(nix eval --json "$flake#nixosConfigurations" --apply builtins.attrNames | jq -r '.[]')
  set -- "${names[@]}"
  read -rp "$action $branch on all ${#names[@]} hosts ($*)? Type yes: " answer
  if [ "$answer" != yes ]; then echo "Cancelled." >&2; exit 1; fi
fi

failed=()
for name in "$@"; do
  echo "== $name"
  nixos-rebuild "$action" --flake "$flake#$name" --target-host "root@$name" --build-host "root@$name" || failed+=("$name")
done
if [ ${#failed[@]} -gt 0 ]; then echo "Failed: ${failed[*]}" >&2; exit 1; fi
