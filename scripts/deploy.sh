#!/usr/bin/env bash
# nix run .#deploy -- [switch|boot|test] [name...]
# Activates this checkout on each named host (default: every host). Each host builds its own system,
# so it pulls from the cache; a commit CI hasn't built yet builds on the host. Reaches hosts as root@<name>.
action=switch
case ${1:-} in switch|boot|test) action=$1; shift ;; esac
if [ $# -eq 0 ]; then mapfile -t names < <(ls hosts); set -- "${names[@]}"; fi
if ! git diff --quiet HEAD; then echo "Uncommitted changes: hosts will report a dirty revision." >&2; fi
failed=()
for name in "$@"; do
  echo "== $name"
  nixos-rebuild "$action" --flake ".#$name" --target-host "root@$name" --build-host "root@$name" || failed+=("$name")
done
if [ ${#failed[@]} -gt 0 ]; then echo "Failed: ${failed[*]}" >&2; exit 1; fi
